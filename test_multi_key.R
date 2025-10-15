#!/usr/bin/env Rscript
# 测试多API KEY功能

cat("========================================\n")
cat("测试多API KEY功能\n")
cat("========================================\n\n")

# 加载模块
source("config/config.R")
source("src/data_collector.R")
source("src/database_manager.R")

# 1. 测试API KEY识别
cat("1. 测试API KEY识别\n")
cat("----------------------------------------\n")
all_keys <- get_all_api_keys()
cat("成功识别", length(all_keys), "个API KEY\n\n")

# 2. 测试数据收集
cat("2. 测试数据收集（最近24小时）\n")
cat("----------------------------------------\n")
usage_data <- fetch_usage_data_all(hours = 24)
cat("数据收集完成\n\n")

# 3. 测试数据保存
cat("3. 测试数据保存\n")
cat("----------------------------------------\n")
result <- save_usage_data(usage_data)
cat("保存结果:\n")
cat("  新增记录:", result$records_added, "\n")
cat("  更新记录:", result$records_updated, "\n\n")

# 4. 测试统计查询
cat("4. 测试按API KEY统计\n")
cat("----------------------------------------\n")
stats <- get_stats_by_api_key()
print(stats)
cat("\n")

# 5. 测试数据库统计
cat("5. 测试数据库总体统计\n")
cat("----------------------------------------\n")
db_stats <- get_database_stats()
cat("总记录数:", db_stats$total_records, "\n")
cat("API KEY数量:", nrow(db_stats$api_key_stats), "\n")
cat("总tokens:", db_stats$total_stats$total_tokens, "\n")
cat("总费用: ¥", db_stats$total_stats$total_cost, "\n")
cat("最后更新:", db_stats$last_update, "\n\n")

cat("========================================\n")
cat("所有测试完成！✓\n")
cat("========================================\n")
