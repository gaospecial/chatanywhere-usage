# 验证数据库中的数据

# 加载必要的模块
source("config/config.R")
source("src/database_manager.R")

cat("=== 验证数据库内容 ===\n\n")

# 1. 获取数据库统计信息
cat("1. 数据库统计信息:\n")
db_stats <- get_database_stats()

if (length(db_stats) > 0) {
  cat("总记录数:", db_stats$total_records, "\n")
  
  if (!is.null(db_stats$total_stats) && nrow(db_stats$total_stats) > 0) {
    cat("总计统计:\n")
    cat("  总tokens:", db_stats$total_stats$total_tokens, "\n")
    cat("  总prompt tokens:", db_stats$total_stats$total_prompt_tokens, "\n")
    cat("  总completion tokens:", db_stats$total_stats$total_completion_tokens, "\n")
    cat("  总请求数:", db_stats$total_stats$total_requests, "\n")
    cat("  总费用:", round(db_stats$total_stats$total_cost, 2), "\n")
  }
  
  if (!is.null(db_stats$time_range) && nrow(db_stats$time_range) > 0) {
    cat("时间范围:", db_stats$time_range$earliest, "到", db_stats$time_range$latest, "\n")
  }
  
  cat("最后更新时间:", db_stats$last_update, "\n")
  
  # 显示最近的小时统计
  if (!is.null(db_stats$hourly_stats) && nrow(db_stats$hourly_stats) > 0) {
    cat("\n最近的小时统计:\n")
    print(db_stats$hourly_stats)
  }
  
  # 显示每日统计
  if (!is.null(db_stats$daily_stats) && nrow(db_stats$daily_stats) > 0) {
    cat("\n每日统计:\n")
    print(db_stats$daily_stats)
  }
} else {
  cat("无法获取统计信息\n")
}

# 2. 直接查询数据库
cat("\n2. 直接查询数据库记录:\n")
con <- DBI::dbConnect(RSQLite::SQLite(), DB_CONFIG$db_path)

tryCatch({
  # 查询所有记录
  all_records <- DBI::dbGetQuery(con, "SELECT * FROM usage_records ORDER BY time")
  
  if (nrow(all_records) > 0) {
    cat("数据库中的所有记录:\n")
    print(all_records)
  } else {
    cat("数据库中没有记录\n")
  }
  
}, error = function(e) {
  cat("查询失败:", e$message, "\n")
}, finally = {
  DBI::dbDisconnect(con)
})

cat("\n=== 验证完成 ===\n")
