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

#' 保存使用数据到数据库
#' @param usage_data 要保存的使用数据
#' @return 操作结果列表
save_usage_data <- function(usage_data) {
  
  if (is.null(usage_data) || nrow(usage_data) == 0) {
    cat("没有数据需要保存\n")
    return(list(success = TRUE, records_added = 0, records_updated = 0))
  }
  
  cat("开始保存", nrow(usage_data), "条记录到数据库...\n")
  
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  records_added <- 0
  records_updated <- 0
  
  tryCatch({
    dbBegin(con)
    
    for (i in 1:nrow(usage_data)) {
      row <- usage_data[i, ]
      
      # 检查记录是否已存在（基于时间）
      existing <- dbGetQuery(con, 
        "SELECT id FROM usage_records WHERE time = ?",
        params = list(as.character(row$time))
      )
      
      if (nrow(existing) > 0) {
        # 更新现有记录
        dbExecute(con, "
          UPDATE usage_records 
          SET prompt_tokens = ?, completion_tokens = ?, total_tokens = ?, 
              request_count = ?, cost = ?, updated_at = CURRENT_TIMESTAMP
          WHERE time = ?
        ", params = list(
          row$prompt_tokens %||% 0,
          row$completion_tokens %||% 0,
          row$total_tokens %||% 0,
          row$request_count %||% 0,
          row$cost %||% 0,
          as.character(row$time)
        ))
        records_updated <- records_updated + 1
        
      } else {
        # 插入新记录
        dbExecute(con, "
          INSERT INTO usage_records 
          (time, prompt_tokens, completion_tokens, total_tokens, request_count, cost)
          VALUES (?, ?, ?, ?, ?, ?)
        ", params = list(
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
    
    dbCommit(con)
    
    cat("数据保存完成！新增:", records_added, "条，更新:", records_updated, "条\n")
    
    return(list(
      success = TRUE,
      records_added = records_added,
      records_updated = records_updated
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

#' 获取数据库统计信息
#' @return 统计信息列表
get_database_stats <- function() {
  
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  
  tryCatch({
    # 总记录数
    total_records <- dbGetQuery(con, "SELECT COUNT(*) as count FROM usage_records")$count
    
    # 按小时统计（替代模型统计，因为新数据结构没有model字段）
    hourly_stats <- dbGetQuery(con, "
      SELECT time, 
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
    
    # 每日统计
    daily_stats <- dbGetQuery(con, "
      SELECT DATE(time) as date, 
             SUM(request_count) as requests,
             SUM(total_tokens) as total_tokens,
             SUM(cost) as total_cost
      FROM usage_records 
      GROUP BY DATE(time)
      ORDER BY date DESC
      LIMIT 30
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
