# 调度器模块
# 负责管理定时任务和自动更新

# 加载必要的库
suppressPackageStartupMessages({
  library(later)
  library(lubridate)
})

# 加载其他模块
# Note: These are now loaded by app.R to avoid path issues
# source("config/config.R")
# source("src/data_collector.R")
# source("src/database_manager.R")

# 全局变量存储调度任务
.scheduler_tasks <- list()

#' 执行数据更新任务
#' 这是定时任务的核心函数
execute_update_task <- function() {
  
  cat("=== 开始执行定时更新任务 ===\n")
  cat("执行时间:", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), "\n")
  
  start_time <- Sys.time()
  
  tryCatch({
    # 获取最后更新时间
    last_update <- get_last_update_time()
    
    # 获取增量数据
    usage_data <- fetch_incremental_data(last_update)
    
    if (is.null(usage_data)) {
      cat("获取数据失败\n")
      log_update(status = "FAILED", error_message = "API请求失败")
      return(FALSE)
    }
    
    # 保存数据到数据库
    save_result <- save_usage_data(usage_data)
    
    # 计算执行时间
    execution_time <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
    
    if (save_result$success) {
      cat("更新任务完成！\n")
      cat("新增记录:", save_result$records_added, "\n")
      cat("更新记录:", save_result$records_updated, "\n")
      cat("执行时间:", round(execution_time, 2), "秒\n")
      
      # 记录成功日志
      log_update(
        records_added = save_result$records_added,
        records_updated = save_result$records_updated,
        status = "SUCCESS",
        query_hours = SCHEDULER_CONFIG$update_hours,
        api_response_time = execution_time
      )
      
      return(TRUE)
    } else {
      cat("保存数据失败:", save_result$error, "\n")
      log_update(status = "FAILED", error_message = save_result$error)
      return(FALSE)
    }
    
  }, error = function(e) {
    cat("更新任务出错:", e$message, "\n")
    log_update(status = "FAILED", error_message = e$message)
    return(FALSE)
  })
}

#' 设置定时调度器
#' @param interval_days 更新间隔天数
#' @param start_immediately 是否立即开始第一次更新
setup_scheduler <- function(interval_days = SCHEDULER_CONFIG$update_interval_days, 
                           start_immediately = FALSE) {
  
  cat("设置定时调度器...\n")
  cat("更新间隔:", interval_days, "天\n")
  
  # 停止现有的调度任务
  stop_scheduler()
  
  # 计算间隔时间（秒）
  interval_seconds <- interval_days * 24 * 60 * 60
  
  # 如果需要立即开始，先执行一次
  if (start_immediately) {
    cat("立即执行第一次更新...\n")
    execute_update_task()
  }
  
  # 设置定时任务
  task_id <- later::later(function() {
    execute_update_task()
    
    # 重新设置下一次任务
    setup_scheduler(interval_days = interval_days, start_immediately = FALSE)
    
  }, delay = interval_seconds)
  
  # 保存任务ID
  .scheduler_tasks$main_update <<- task_id
  
  next_run_time <- Sys.time() + seconds(interval_seconds)
  cat("调度器设置完成！\n")
  cat("下次更新时间:", format(next_run_time, "%Y-%m-%d %H:%M:%S"), "\n")
  
  return(task_id)
}

#' 停止调度器
stop_scheduler <- function() {
  
  if (length(.scheduler_tasks) > 0) {
    for (task_name in names(.scheduler_tasks)) {
      tryCatch({
        later::cancel(.scheduler_tasks[[task_name]])
        cat("停止调度任务:", task_name, "\n")
      }, error = function(e) {
        cat("停止任务失败:", task_name, "-", e$message, "\n")
      })
    }
    .scheduler_tasks <<- list()
  }
  
  cat("所有调度任务已停止\n")
}

#' 检查调度器状态
check_scheduler_status <- function() {
  
  cat("=== 调度器状态 ===\n")
  
  if (length(.scheduler_tasks) == 0) {
    cat("当前没有运行的调度任务\n")
    return(list(running = FALSE, tasks = 0))
  }
  
  cat("运行中的任务数:", length(.scheduler_tasks), "\n")
  cat("任务列表:", paste(names(.scheduler_tasks), collapse = ", "), "\n")
  
  # 检查最后更新时间
  last_update <- get_last_update_time()
  if (!is.null(last_update)) {
    cat("最后更新时间:", format(last_update, "%Y-%m-%d %H:%M:%S"), "\n")
    
    # 计算下次更新时间
    next_update <- last_update + days(SCHEDULER_CONFIG$update_interval_days)
    cat("预计下次更新:", format(next_update, "%Y-%m-%d %H:%M:%S"), "\n")
    
    # 检查是否需要更新
    if (Sys.time() > next_update) {
      cat("警告: 已超过预定更新时间！\n")
    }
  }
  
  return(list(
    running = TRUE,
    tasks = length(.scheduler_tasks),
    last_update = last_update
  ))
}

#' 手动触发更新
manual_update <- function() {
  
  cat("手动触发数据更新...\n")
  
  result <- execute_update_task()
  
  if (result) {
    cat("手动更新完成！\n")
  } else {
    cat("手动更新失败！\n")
  }
  
  return(result)
}

#' 设置每日清理任务
#' 每天凌晨执行数据库清理和备份
setup_daily_maintenance <- function() {
  
  cat("设置每日维护任务...\n")
  
  # 计算到下一个凌晨2点的时间
  now <- Sys.time()
  next_2am <- ceiling_date(now, "day") + hours(2)
  
  # 如果现在已经过了今天的2点，则设置为明天2点
  if (now > (floor_date(now, "day") + hours(2))) {
    next_2am <- next_2am + days(1)
  }
  
  delay_seconds <- as.numeric(difftime(next_2am, now, units = "secs"))
  
  # 设置维护任务
  maintenance_task <- later::later(function() {
    
    cat("=== 执行每日维护任务 ===\n")
    cat("执行时间:", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), "\n")
    
    # 备份数据库
    backup_result <- backup_database()
    
    # 清理旧数据（保留1年）
    cleanup_result <- cleanup_old_data(days_to_keep = 365)
    
    cat("每日维护任务完成\n")
    
    # 重新设置明天的维护任务
    setup_daily_maintenance()
    
  }, delay = delay_seconds)
  
  .scheduler_tasks$daily_maintenance <<- maintenance_task
  
  cat("每日维护任务设置完成！\n")
  cat("下次执行时间:", format(next_2am, "%Y-%m-%d %H:%M:%S"), "\n")
  
  return(maintenance_task)
}

#' 智能调度器
#' 根据使用模式自动调整更新频率
setup_smart_scheduler <- function() {
  
  cat("设置智能调度器...\n")
  
  # 分析最近的使用模式
  recent_data <- query_usage_data(
    start_date = Sys.time() - days(7),
    end_date = Sys.time()
  )
  
  if (nrow(recent_data) == 0) {
    cat("没有最近数据，使用默认调度\n")
    setup_scheduler()
    return()
  }
  
  # 计算每日平均请求数
  daily_requests <- recent_data %>%
    mutate(date = as.Date(timestamp)) %>%
    count(date) %>%
    summarise(avg_requests = mean(n)) %>%
    pull(avg_requests)
  
  # 根据使用频率调整更新间隔
  if (daily_requests > 100) {
    # 高频使用，每天更新
    interval_days <- 1
    cat("检测到高频使用，设置每日更新\n")
  } else if (daily_requests > 20) {
    # 中频使用，每3天更新
    interval_days <- 3
    cat("检测到中频使用，设置每3天更新\n")
  } else {
    # 低频使用，每周更新
    interval_days <- 7
    cat("检测到低频使用，设置每周更新\n")
  }
  
  setup_scheduler(interval_days = interval_days)
}

#' 获取调度器配置
get_scheduler_config <- function() {
  
  return(list(
    update_interval_days = SCHEDULER_CONFIG$update_interval_days,
    update_hours = SCHEDULER_CONFIG$update_hours,
    log_level = SCHEDULER_CONFIG$log_level,
    auto_update_enabled = TRUE,
    tasks_running = length(.scheduler_tasks),
    last_update = get_last_update_time()
  ))
}

#' 初始化调度器系统
#' 在应用启动时调用
init_scheduler <- function(auto_start = TRUE) {
  
  cat("初始化调度器系统...\n")
  
  # 检查数据库状态
  if (!check_database()) {
    cat("数据库未初始化，正在初始化...\n")
    init_database()
  }
  
  # 验证配置
  validate_config()
  
  if (auto_start) {
    # 设置主要的更新调度器
    setup_scheduler(start_immediately = TRUE)
    
    # 设置每日维护任务
    setup_daily_maintenance()
    
    cat("调度器系统初始化完成！\n")
  } else {
    cat("调度器系统已准备就绪，但未自动启动\n")
  }
}

# 在脚本加载时的清理工作
.onLoad <- function() {
  # 确保在R会话结束时停止所有任务
  reg.finalizer(.GlobalEnv, function(e) {
    stop_scheduler()
  }, onexit = TRUE)
}
