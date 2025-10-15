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
  port = 3839,  # 改用 3839 端口避免冲突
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

# 获取所有API KEY
get_all_api_keys <- function() {
  # 从环境变量中获取所有以 CHATANYWHERE_API_KEY 开头的变量
  all_env <- Sys.getenv()
  api_key_vars <- names(all_env)[grepl("^CHATANYWHERE_API_KEY", names(all_env))]
  
  # 按变量名排序，确保编号的KEY在前
  api_key_vars <- sort(api_key_vars)
  
  # 提取所有API KEY
  api_keys <- list()
  
  for (var_name in api_key_vars) {
    key_value <- all_env[[var_name]]
    if (key_value != "" && nchar(key_value) > 0) {
      
      # 提取KEY的编号或使用变量名
      if (var_name == "CHATANYWHERE_API_KEY") {
        key_name <- "default"
      } else {
        # 从 CHATANYWHERE_API_KEY_1 中提取 "1"
        key_name <- sub("CHATANYWHERE_API_KEY_", "", var_name)
      }
      
      api_keys[[key_name]] <- list(
        name = key_name,
        key = key_value,
        # 截取KEY的前8位和后4位用于显示
        display_name = paste0("KEY_", key_name, " (", substr(key_value, 1, 8), "...", substr(key_value, nchar(key_value)-3, nchar(key_value)), ")")
      )
    }
  }
  
  if (length(api_keys) == 0) {
    stop("未找到任何 CHATANYWHERE_API_KEY 环境变量")
  }
  
  cat("找到", length(api_keys), "个API KEY\n")
  return(api_keys)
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
