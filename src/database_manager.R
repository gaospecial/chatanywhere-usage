# 数据库管理模块
# 负责数据的存储、更新和查询操作

# 加载必要的库
suppressPackageStartupMessages({
  library(DBI)
  library(RSQLite)
  library(dplyr)
  library(lubridate)
})

# 加载配置和其他模块
# Note: These are now loaded by app.R to avoid path issues
# source("config/config.R")
# source("config/database_setup.R")

#' 保存使用数据到数据库（支持多个API KEY）
#' @param usage_data_list 要保存的使用数据列表（按API KEY分组）或单个data.frame
#' @return 操作结果列表
save_usage_data <- function(usage_data_list) {
  
  # 兼容旧版本：如果传入的是data.frame，转换为列表
  if (is.data.frame(usage_data_list)) {
    # 检查是否有api_key_name列
    if ("api_key_name" %in% names(usage_data_list)) {
      # 按api_key_name分组
      usage_data_list <- split(usage_data_list, usage_data_list$api_key_name)
    } else {
      # 使用默认KEY名称
      usage_data_list <- list(default = usage_data_list)
    }
  }
  
  if (is.null(usage_data_list) || length(usage_data_list) == 0) {
    cat("没有数据需要保存\n")
    return(list(success = TRUE, records_added = 0, records_updated = 0))
  }
  
  cat("\n开始保存数据到数据库...\n")
  
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  total_records_added <- 0
  total_records_updated <- 0
  
  tryCatch({
    dbBegin(con)
    
    # 遍历每个API KEY的数据
    for (key_name in names(usage_data_list)) {
      usage_data <- usage_data_list[[key_name]]
      
      if (is.null(usage_data) || nrow(usage_data) == 0) {
        next
      }
      
      cat("\n保存 API KEY [", key_name, "] 的", nrow(usage_data), "条记录...\n", sep = "")
      
      records_added <- 0
      records_updated <- 0
      
      # 确保API KEY信息存在于api_keys表中
      existing_key <- dbGetQuery(con, 
        "SELECT id FROM api_keys WHERE key_name = ?",
        params = list(key_name)
      )
      
      if (nrow(existing_key) == 0) {
        # 插入新的API KEY信息
        display_name <- paste0("KEY_", key_name)
        dbExecute(con, "
          INSERT INTO api_keys (key_name, display_name)
          VALUES (?, ?)
        ", params = list(key_name, display_name))
        cat("  新增API KEY信息:", display_name, "\n")
      }
      
      # 保存使用记录
      for (i in 1:nrow(usage_data)) {
        row <- usage_data[i, ]
        
        # 检查记录是否已存在（基于API KEY和时间）
        existing <- dbGetQuery(con, 
          "SELECT id FROM usage_records WHERE api_key_name = ? AND time = ?",
          params = list(key_name, as.character(row$time))
        )
        
        if (nrow(existing) > 0) {
          # 更新现有记录
          dbExecute(con, "
            UPDATE usage_records 
            SET prompt_tokens = ?, completion_tokens = ?, total_tokens = ?, 
                request_count = ?, cost = ?, updated_at = CURRENT_TIMESTAMP
            WHERE api_key_name = ? AND time = ?
          ", params = list(
            row$prompt_tokens %||% 0,
            row$completion_tokens %||% 0,
            row$total_tokens %||% 0,
            row$request_count %||% 0,
            row$cost %||% 0,
            key_name,
            as.character(row$time)
          ))
          records_updated <- records_updated + 1
          
        } else {
          # 插入新记录
          dbExecute(con, "
            INSERT INTO usage_records 
            (api_key_name, time, prompt_tokens, completion_tokens, total_tokens, request_count, cost)
            VALUES (?, ?, ?, ?, ?, ?, ?)
          ", params = list(
            key_name,
            as.character(row$time),
            row$prompt_tokens %||% 0,
            row$completion_tokens %||% 0,
            row$total_tokens %||% 0,
            row$request_count %||% 0,
            row$cost %||% 0
          ))
          records_added <- records_added + 1
        }
      }
      
      cat("  完成！新增:", records_added, "条，更新:", records_updated, "条\n")
      total_records_added <- total_records_added + records_added
      total_records_updated <- total_records_updated + records_updated
    }
    
    dbCommit(con)
    
    cat("\n所有数据保存完成！总计新增:", total_records_added, "条，更新:", total_records_updated, "条\n")
    
    return(list(
      success = TRUE,
      records_added = total_records_added,
      records_updated = total_records_updated
    ))
    
  }, error = function(e) {
    dbRollback(con)
    cat("数据保存失败:", e$message, "\n")
    return(list(
      success = FALSE,
      error = e$message,
      records_added = 0,
      records_updated = 0
    ))
  }, finally = {
    dbDisconnect(con)
  })
}

#' 查询使用数据
#' @param start_date 开始日期
#' @param end_date 结束日期
#' @param model 模型过滤器
#' @param limit 返回记录数限制
#' @return 查询结果data.frame
query_usage_data <- function(start_date = NULL, end_date = NULL, model = NULL, limit = NULL) {
  
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  
  tryCatch({
    # 构建查询条件
    where_conditions <- c()
    params <- list()
    
    if (!is.null(start_date)) {
      where_conditions <- c(where_conditions, "time >= ?")
      params <- c(params, list(as.character(start_date)))
    }
    
    if (!is.null(end_date)) {
      where_conditions <- c(where_conditions, "time <= ?")
      params <- c(params, list(as.character(end_date)))
    }
    
    if (!is.null(model) && model != "%" && model != "") {
      where_conditions <- c(where_conditions, "model LIKE ?")
      params <- c(params, list(paste0("%", model, "%")))
    }
    
    # 构建SQL查询
    sql <- "SELECT * FROM usage_records"
    
    if (length(where_conditions) > 0) {
      sql <- paste(sql, "WHERE", paste(where_conditions, collapse = " AND "))
    }
    
    sql <- paste(sql, "ORDER BY time DESC")
    
    if (!is.null(limit)) {
      sql <- paste(sql, "LIMIT", limit)
    }
    
    # 执行查询
    result <- dbGetQuery(con, sql, params = params)
    
    # 转换时间戳
    if (nrow(result) > 0) {
      result$time <- as.POSIXct(result$time, tz = "UTC")
      result$created_at <- as.POSIXct(result$created_at, tz = "UTC")
      result$updated_at <- as.POSIXct(result$updated_at, tz = "UTC")
    }
    
    return(result)
    
  }, error = function(e) {
    cat("查询数据失败:", e$message, "\n")
    return(data.frame())
  }, finally = {
    dbDisconnect(con)
  })
}

#' 获取所有API KEY列表
#' @return API KEY列表
get_api_keys_from_db <- function() {
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  
  tryCatch({
    result <- dbGetQuery(con, "
      SELECT key_name, display_name, is_active 
      FROM api_keys 
      WHERE is_active = 1
      ORDER BY key_name
    ")
    return(result)
  }, error = function(e) {
    cat("获取API KEY列表失败:", e$message, "\n")
    return(data.frame())
  }, finally = {
    dbDisconnect(con)
  })
}

#' 获取按API KEY分组的统计信息
#' @param api_key_name API KEY名称（可选，为NULL时返回所有KEY的统计）
#' @return 统计信息列表
get_stats_by_api_key <- function(api_key_name = NULL) {
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  
  tryCatch({
    where_clause <- if (!is.null(api_key_name)) {
      paste0("WHERE api_key_name = '", api_key_name, "'")
    } else {
      ""
    }
    
    # 按API KEY统计
    api_key_stats <- dbGetQuery(con, paste0("
      SELECT 
        api_key_name,
        COUNT(*) as record_count,
        SUM(total_tokens) as total_tokens,
        SUM(prompt_tokens) as total_prompt_tokens,
        SUM(completion_tokens) as total_completion_tokens,
        SUM(request_count) as total_requests,
        SUM(cost) as total_cost,
        MIN(time) as earliest_time,
        MAX(time) as latest_time
      FROM usage_records
      ", where_clause, "
      GROUP BY api_key_name
      ORDER BY api_key_name
    "))
    
    return(api_key_stats)
    
  }, error = function(e) {
    cat("获取API KEY统计失败:", e$message, "\n")
    return(data.frame())
  }, finally = {
    dbDisconnect(con)
  })
}

#' 获取数据库统计信息（支持多API KEY）
#' @return 统计信息列表
get_database_stats <- function() {
  
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  
  tryCatch({
    # 总记录数
    total_records <- dbGetQuery(con, "SELECT COUNT(*) as count FROM usage_records")$count
    
    # 按API KEY统计
    api_key_stats <- get_stats_by_api_key()
    
    # 按小时统计
    hourly_stats <- dbGetQuery(con, "
      SELECT api_key_name, time, 
             total_tokens, 
             request_count, 
             cost,
             prompt_tokens,
             completion_tokens
      FROM usage_records 
      ORDER BY time DESC
      LIMIT 10
    ")
    
    # 时间范围
    time_range <- dbGetQuery(con, "
      SELECT MIN(time) as earliest, MAX(time) as latest
      FROM usage_records
    ")
    
    # 每日统计（按API KEY分组）
    daily_stats <- dbGetQuery(con, "
      SELECT api_key_name, DATE(time) as date, 
             SUM(request_count) as requests,
             SUM(total_tokens) as total_tokens,
             SUM(cost) as total_cost
      FROM usage_records 
      GROUP BY api_key_name, DATE(time)
      ORDER BY date DESC, api_key_name
      LIMIT 100
    ")
    
    # 总计统计
    total_stats <- dbGetQuery(con, "
      SELECT 
        SUM(total_tokens) as total_tokens,
        SUM(prompt_tokens) as total_prompt_tokens,
        SUM(completion_tokens) as total_completion_tokens,
        SUM(request_count) as total_requests,
        SUM(cost) as total_cost
      FROM usage_records
    ")
    
    # 最近更新信息
    last_update <- dbGetQuery(con, "
      SELECT value as last_update 
      FROM system_config 
      WHERE key = 'last_update'
    ")$last_update
    
    return(list(
      total_records = total_records,
      api_key_stats = api_key_stats,
      hourly_stats = hourly_stats,
      time_range = time_range,
      daily_stats = daily_stats,
      total_stats = total_stats,
      last_update = last_update
    ))
    
  }, error = function(e) {
    cat("获取统计信息失败:", e$message, "\n")
    return(list())
  }, finally = {
    dbDisconnect(con)
  })
}

#' 记录更新日志
#' @param records_added 新增记录数
#' @param records_updated 更新记录数
#' @param status 更新状态
#' @param error_message 错误信息
#' @param query_hours 查询时间范围
#' @param api_response_time API响应时间
log_update <- function(records_added = 0, records_updated = 0, status = "SUCCESS", 
                       error_message = NULL, query_hours = NULL, api_response_time = NULL) {
  
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  
  tryCatch({
    # 确保所有参数都是标量
    records_added <- if (length(records_added) == 0) 0 else as.integer(records_added[1])
    records_updated <- if (length(records_updated) == 0) 0 else as.integer(records_updated[1])
    status <- if (length(status) == 0) "SUCCESS" else as.character(status[1])
    error_message <- if (is.null(error_message) || length(error_message) == 0) NA else as.character(error_message[1])
    query_hours <- if (is.null(query_hours) || length(query_hours) == 0) NA else as.numeric(query_hours[1])
    api_response_time <- if (is.null(api_response_time) || length(api_response_time) == 0) NA else as.numeric(api_response_time[1])
    
    dbExecute(con, "
      INSERT INTO update_logs 
      (records_added, records_updated, status, error_message, query_hours, api_response_time)
      VALUES (?, ?, ?, ?, ?, ?)
    ", params = list(
      records_added,
      records_updated,
      status,
      error_message,
      query_hours,
      api_response_time
    ))
    
    # 更新最后更新时间
    dbExecute(con, "
      UPDATE system_config 
      SET value = ?, updated_at = CURRENT_TIMESTAMP 
      WHERE key = 'last_update'
    ", params = list(as.character(Sys.time())))
    
  }, error = function(e) {
    cat("记录更新日志失败:", e$message, "\n")
  }, finally = {
    dbDisconnect(con)
  })
}

#' 获取最后更新时间
#' @return 最后更新时间
get_last_update_time <- function() {
  
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  
  tryCatch({
    result <- dbGetQuery(con, "
      SELECT value FROM system_config WHERE key = 'last_update'
    ")
    
    if (nrow(result) > 0 && result$value != "1970-01-01 00:00:00") {
      return(as.POSIXct(result$value, tz = "UTC"))
    } else {
      return(NULL)
    }
    
  }, error = function(e) {
    cat("获取最后更新时间失败:", e$message, "\n")
    return(NULL)
  }, finally = {
    dbDisconnect(con)
  })
}

#' 清理旧数据
#' @param days_to_keep 保留天数
#' @return 清理结果
cleanup_old_data <- function(days_to_keep = 365) {
  
  cutoff_date <- Sys.time() - days(days_to_keep)
  
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  
  tryCatch({
    # 查询要删除的记录数
    count_query <- dbGetQuery(con, "
      SELECT COUNT(*) as count FROM usage_records WHERE time < ?
    ", params = list(as.character(cutoff_date)))
    
    records_to_delete <- count_query$count
    
    if (records_to_delete > 0) {
      # 删除旧记录
      dbExecute(con, "
        DELETE FROM usage_records WHERE time < ?
      ", params = list(as.character(cutoff_date)))
      
      # 清理更新日志
      dbExecute(con, "
        DELETE FROM update_logs WHERE update_time < ?
      ", params = list(as.character(cutoff_date)))
      
      # 优化数据库
      dbExecute(con, "VACUUM")
      
      cat("清理完成，删除了", records_to_delete, "条旧记录\n")
      
      return(list(success = TRUE, deleted_records = records_to_delete))
    } else {
      cat("没有需要清理的旧数据\n")
      return(list(success = TRUE, deleted_records = 0))
    }
    
  }, error = function(e) {
    cat("清理旧数据失败:", e$message, "\n")
    return(list(success = FALSE, error = e$message))
  }, finally = {
    dbDisconnect(con)
  })
}

#' 导出数据
#' @param output_file 输出文件路径
#' @param start_date 开始日期
#' @param end_date 结束日期
#' @param format 导出格式 ("csv", "json")
#' @return 导出结果
export_data <- function(output_file, start_date = NULL, end_date = NULL, format = "csv") {
  
  # 查询数据
  data <- query_usage_data(start_date = start_date, end_date = end_date)
  
  if (nrow(data) == 0) {
    cat("没有数据可导出\n")
    return(list(success = FALSE, message = "没有数据"))
  }
  
  tryCatch({
    if (format == "csv") {
      write.csv(data, output_file, row.names = FALSE)
    } else if (format == "json") {
      jsonlite::write_json(data, output_file, pretty = TRUE)
    } else {
      stop("不支持的导出格式:", format)
    }
    
    cat("数据导出完成:", output_file, "\n")
    cat("导出记录数:", nrow(data), "\n")
    
    return(list(
      success = TRUE,
      file = output_file,
      records = nrow(data)
    ))
    
  }, error = function(e) {
    cat("数据导出失败:", e$message, "\n")
    return(list(success = FALSE, error = e$message))
  })
}

# 辅助函数：处理NULL值
`%||%` <- function(x, y) {
  if (is.null(x) || is.na(x)) y else x
}
