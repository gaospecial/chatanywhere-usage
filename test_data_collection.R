# 测试数据收集功能

# 加载必要的模块
source("config/config.R")
source("src/data_collector.R")
source("src/database_manager.R")

cat("=== 测试ChatAnywhere API数据收集 ===\n\n")

# 1. 测试API连接
cat("1. 测试API连接...\n")
api_test_result <- test_api_connection()

if (!api_test_result) {
  cat("API连接测试失败，停止测试\n")
  quit(status = 1)
}

# 2. 测试获取数据
cat("\n2. 测试获取使用数据...\n")
cat("尝试获取最近24小时的数据...\n")

usage_data <- fetch_usage_data(hours = 24)

if (is.null(usage_data)) {
  cat("获取数据失败\n")
} else {
  cat("成功获取数据！\n")
  cat("记录数:", nrow(usage_data), "\n")
  
  if (nrow(usage_data) > 0) {
    cat("数据预览:\n")
    print(head(usage_data))
    
    # 3. 测试保存数据
    cat("\n3. 测试保存数据到数据库...\n")
    save_result <- save_usage_data(usage_data)
    
    if (save_result$success) {
      cat("数据保存成功！\n")
      cat("新增记录:", save_result$records_added, "\n")
      cat("更新记录:", save_result$records_updated, "\n")
      
      # 4. 验证数据库中的数据
      cat("\n4. 验证数据库中的数据...\n")
      db_stats <- get_database_stats()
      cat("数据库总记录数:", db_stats$total_records, "\n")
      
      if (db_stats$total_records > 0) {
        cat("模型统计:\n")
        print(db_stats$model_stats)
      }
    } else {
      cat("数据保存失败:", save_result$error, "\n")
    }
  } else {
    cat("API返回空数据，可能是最近24小时内没有使用记录\n")
    
    # 尝试获取更长时间范围的数据
    cat("\n尝试获取最近7天的数据...\n")
    usage_data_7d <- fetch_usage_data(hours = 24 * 7)
    
    if (!is.null(usage_data_7d) && nrow(usage_data_7d) > 0) {
      cat("成功获取7天数据！记录数:", nrow(usage_data_7d), "\n")
      
      # 保存7天数据
      save_result_7d <- save_usage_data(usage_data_7d)
      if (save_result_7d$success) {
        cat("7天数据保存成功！\n")
        cat("新增记录:", save_result_7d$records_added, "\n")
      }
    } else {
      cat("7天内也没有使用记录\n")
    }
  }
}

cat("\n=== 测试完成 ===\n")
