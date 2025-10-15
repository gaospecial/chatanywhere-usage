#!/usr/bin/env Rscript
# 收集所有API KEY的使用数据

# 加载必要的模块
source("config/config.R")
source("src/data_collector.R")
source("src/database_manager.R")

cat("========================================\n")
cat("ChatAnywhere 多API KEY数据收集脚本\n")
cat("========================================\n\n")

# 显示所有API KEY
cat("1. 检查API KEY配置\n")
all_keys <- get_all_api_keys()
cat("\n")

# 收集数据
cat("2. 开始收集所有API KEY的使用数据\n")
usage_data <- fetch_usage_data_all(hours = 24 * 30)  # 查询最近30天的数据

# 保存数据
cat("\n3. 保存数据到数据库\n")
result <- save_usage_data(usage_data)

# 显示统计信息
cat("\n4. 数据库统计信息\n")
cat("========================================\n")
stats <- get_stats_by_api_key()
print(stats)

cat("\n========================================\n")
cat("数据收集完成！\n")
cat("新增记录:", result$records_added, "条\n")
cat("更新记录:", result$records_updated, "条\n")
cat("========================================\n")
