# ChatAnywhere API 用量监控系统配置文件

# API配置
API_CONFIG <- list(
  base_url = "https://api.chatanywhere.tech/v1/query/usage_details",
  timeout = 30,
  retry_times = 3,
  retry_delay = 2
)

# 数据库配置
DB_CONFIG <- list(
  db_path = "data/usage.db",
  backup_path = "data/backups/",
  max_backup_files = 10
)

# 调度配置
SCHEDULER_CONFIG <- list(
  update_interval_days = 7,  # 每7天更新一次
  update_hours = 24 * 30,    # 查询最近30天的数据
  log_level = "INFO"
)

# Dashboard配置
DASHBOARD_CONFIG <- list(
  port = 3838,
  host = "127.0.0.1",
  launch_browser = TRUE,
  refresh_interval = 30  # 秒
)

# 日志配置
LOG_CONFIG <- list(
  log_file = "logs/app.log",
  max_log_size = 10 * 1024 * 1024,  # 10MB
  log_rotation = TRUE
)

# 获取API KEY
get_api_key <- function() {
  api_key <- Sys.getenv("CHATANYWHERE_API_KEY")
  if (api_key == "") {
    stop("请设置环境变量 CHATANYWHERE_API_KEY")
  }
  return(api_key)
}

# 验证配置
validate_config <- function() {
  # 检查必要的目录
  required_dirs <- c("data", "logs", "data/backups")
  for (dir in required_dirs) {
    if (!dir.exists(dir)) {
      dir.create(dir, recursive = TRUE)
      cat("创建目录:", dir, "\n")
    }
  }
  
  # 检查API KEY
  tryCatch({
    get_api_key()
    cat("API KEY 配置正确\n")
  }, error = function(e) {
    cat("警告:", e$message, "\n")
  })
}
