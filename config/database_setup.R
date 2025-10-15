# 数据库初始化脚本

# 加载必要的库
suppressPackageStartupMessages({
  library(DBI)
  library(RSQLite)
  library(dplyr)
})

# 加载配置
source("config/config.R")

#' 初始化数据库
#' 创建必要的表结构
init_database <- function() {
  # 确保数据目录存在
  if (!dir.exists(dirname(DB_CONFIG$db_path))) {
    dir.create(dirname(DB_CONFIG$db_path), recursive = TRUE)
  }
  
  # 连接数据库
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  
  tryCatch({
    # 创建使用记录表（按小时聚合的数据，支持多个API KEY）
    dbExecute(con, "
      CREATE TABLE IF NOT EXISTS usage_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        api_key_name TEXT NOT NULL,
        time DATETIME NOT NULL,
        prompt_tokens INTEGER NOT NULL DEFAULT 0,
        completion_tokens INTEGER NOT NULL DEFAULT 0,
        total_tokens INTEGER NOT NULL DEFAULT 0,
        request_count INTEGER NOT NULL DEFAULT 0,
        cost REAL NOT NULL DEFAULT 0,
        created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
        updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(api_key_name, time)
      )
    ")
    
    # 创建索引以提高查询性能
    dbExecute(con, "CREATE INDEX IF NOT EXISTS idx_api_key_time ON usage_records(api_key_name, time)")
    dbExecute(con, "CREATE INDEX IF NOT EXISTS idx_time ON usage_records(time)")
    dbExecute(con, "CREATE INDEX IF NOT EXISTS idx_cost ON usage_records(cost)")
    
    # 创建API KEY信息表
    dbExecute(con, "
      CREATE TABLE IF NOT EXISTS api_keys (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        key_name TEXT NOT NULL UNIQUE,
        display_name TEXT NOT NULL,
        is_active INTEGER DEFAULT 1,
        created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
        updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
      )
    ")
    
    # 创建数据更新日志表
    dbExecute(con, "
      CREATE TABLE IF NOT EXISTS update_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        update_time DATETIME DEFAULT CURRENT_TIMESTAMP,
        records_added INTEGER DEFAULT 0,
        records_updated INTEGER DEFAULT 0,
        status TEXT DEFAULT 'SUCCESS',
        error_message TEXT,
        query_hours INTEGER,
        api_response_time REAL
      )
    ")
    
    # 创建系统配置表
    dbExecute(con, "
      CREATE TABLE IF NOT EXISTS system_config (
        key TEXT PRIMARY KEY,
        value TEXT,
        description TEXT,
        updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
      )
    ")
    
    # 插入默认配置（使用INSERT OR IGNORE避免重复）
    dbExecute(con, "
      INSERT OR IGNORE INTO system_config (key, value, description) VALUES 
      ('last_update', '1970-01-01 00:00:00', '最后更新时间'),
      ('auto_update_enabled', 'true', '是否启用自动更新'),
      ('update_interval_days', '7', '更新间隔天数')
    ")
    
    cat("数据库初始化完成！\n")
    cat("数据库路径:", DB_CONFIG$db_path, "\n")
    
    # 显示表信息
    tables <- dbListTables(con)
    cat("创建的表:", paste(tables, collapse = ", "), "\n")
    
    return(TRUE)
    
  }, error = function(e) {
    cat("数据库初始化失败:", e$message, "\n")
    return(FALSE)
  }, finally = {
    dbDisconnect(con)
  })
}

#' 检查数据库状态
check_database <- function() {
  if (!file.exists(DB_CONFIG$db_path)) {
    cat("数据库文件不存在，需要初始化\n")
    return(FALSE)
  }
  
  con <- dbConnect(SQLite(), DB_CONFIG$db_path)
  
  tryCatch({
    tables <- dbListTables(con)
    required_tables <- c("usage_records", "update_logs", "system_config")
    
    missing_tables <- setdiff(required_tables, tables)
    if (length(missing_tables) > 0) {
      cat("缺少表:", paste(missing_tables, collapse = ", "), "\n")
      return(FALSE)
    }
    
    # 检查记录数量
    record_count <- dbGetQuery(con, "SELECT COUNT(*) as count FROM usage_records")$count
    cat("数据库状态正常，包含", record_count, "条使用记录\n")
    
    return(TRUE)
    
  }, error = function(e) {
    cat("数据库检查失败:", e$message, "\n")
    return(FALSE)
  }, finally = {
    dbDisconnect(con)
  })
}

#' 备份数据库
backup_database <- function() {
  if (!file.exists(DB_CONFIG$db_path)) {
    cat("数据库文件不存在，无法备份\n")
    return(FALSE)
  }
  
  # 确保备份目录存在
  if (!dir.exists(DB_CONFIG$backup_path)) {
    dir.create(DB_CONFIG$backup_path, recursive = TRUE)
  }
  
  # 生成备份文件名
  timestamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
  backup_file <- file.path(DB_CONFIG$backup_path, paste0("usage_backup_", timestamp, ".db"))
  
  tryCatch({
    file.copy(DB_CONFIG$db_path, backup_file)
    cat("数据库备份完成:", backup_file, "\n")
    
    # 清理旧备份文件
    cleanup_old_backups()
    
    return(TRUE)
  }, error = function(e) {
    cat("数据库备份失败:", e$message, "\n")
    return(FALSE)
  })
}

#' 清理旧备份文件
cleanup_old_backups <- function() {
  if (!dir.exists(DB_CONFIG$backup_path)) {
    return()
  }
  
  backup_files <- list.files(DB_CONFIG$backup_path, pattern = "usage_backup_.*\\.db$", full.names = TRUE)
  
  if (length(backup_files) > DB_CONFIG$max_backup_files) {
    # 按修改时间排序，删除最旧的文件
    file_info <- file.info(backup_files)
    old_files <- backup_files[order(file_info$mtime)][1:(length(backup_files) - DB_CONFIG$max_backup_files)]
    
    for (file in old_files) {
      file.remove(file)
      cat("删除旧备份文件:", basename(file), "\n")
    }
  }
}

# 如果直接运行此脚本，则初始化数据库
if (!interactive()) {
  validate_config()
  init_database()
}
