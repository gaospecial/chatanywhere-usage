# ChatAnywhere API 用量监控系统 - 安装脚本
# 
# 此脚本将安装所有必需的R包并设置项目环境

cat("=== ChatAnywhere API 用量监控系统安装脚本 ===\n\n")

# 检查R版本
if (getRversion() < "4.0.0") {
  stop("此项目需要R版本4.0.0或更高版本，当前版本：", R.version.string)
}

cat("✓ R版本检查通过：", R.version.string, "\n")

# 必需的包列表
required_packages <- c(
  # 核心包
  "dplyr",
  "lubridate",
  "httr",
  "jsonlite",
  
  # 数据库
  "DBI",
  "RSQLite",
  
  # Shiny和Dashboard
  "shiny",
  "shinydashboard",
  "DT",
  "plotly",
  "shinycssloaders",
  "shinyWidgets",
  
  # 调度和任务
  "later",
  "cronR"
)

# 检查并安装包的函数
install_if_missing <- function(package) {
  if (!require(package, character.only = TRUE, quietly = TRUE)) {
    cat("正在安装包:", package, "\n")
    install.packages(package, dependencies = TRUE, repos = "https://cran.rstudio.com/")
    
    # 验证安装
    if (!require(package, character.only = TRUE, quietly = TRUE)) {
      stop("包安装失败: ", package)
    } else {
      cat("✓ 包安装成功:", package, "\n")
    }
  } else {
    cat("✓ 包已存在:", package, "\n")
  }
}

# 安装所有必需的包
cat("\n开始安装必需的R包...\n")
cat("这可能需要几分钟时间，请耐心等待...\n\n")

for (pkg in required_packages) {
  tryCatch({
    install_if_missing(pkg)
  }, error = function(e) {
    cat("✗ 安装包失败:", pkg, "- 错误:", e$message, "\n")
  })
}

# 验证所有包是否正确安装
cat("\n验证包安装状态...\n")
missing_packages <- c()

for (pkg in required_packages) {
  if (!require(pkg, character.only = TRUE, quietly = TRUE)) {
    missing_packages <- c(missing_packages, pkg)
  }
}

if (length(missing_packages) > 0) {
  cat("✗ 以下包安装失败:\n")
  for (pkg in missing_packages) {
    cat("  -", pkg, "\n")
  }
  cat("\n请手动安装这些包或检查网络连接。\n")
  stop("包安装不完整")
} else {
  cat("✓ 所有必需的包都已成功安装！\n")
}

# 设置项目环境
cat("\n设置项目环境...\n")

# 加载配置
source("config/config.R")

# 初始化数据库
cat("初始化数据库...\n")
source("config/database_setup.R")

if (init_database()) {
  cat("✓ 数据库初始化成功\n")
} else {
  cat("✗ 数据库初始化失败\n")
}

# 检查API密钥
api_key <- Sys.getenv("CHATANYWHERE_API_KEY")
if (api_key == "") {
  cat("\n⚠️  警告: 未设置CHATANYWHERE_API_KEY环境变量\n")
  cat("请在系统环境变量中设置您的API密钥，或在.Renviron文件中添加：\n")
  cat("CHATANYWHERE_API_KEY=your_api_key_here\n")
} else {
  cat("✓ API密钥已设置\n")
}

# 创建必要的目录
dirs_to_create <- c("data", "logs", "backups")
for (dir in dirs_to_create) {
  if (!dir.exists(dir)) {
    dir.create(dir, recursive = TRUE)
    cat("✓ 创建目录:", dir, "\n")
  }
}

cat("\n=== 安装完成 ===\n")
cat("项目已成功设置！\n\n")
cat("下一步操作：\n")
cat("1. 确保设置了CHATANYWHERE_API_KEY环境变量\n")
cat("2. 运行 source('run.R') 启动Dashboard\n")
cat("3. 或运行 source('src/data_collector.R'); manual_update() 手动更新数据\n\n")
cat("如需帮助，请查看README.md文件。\n")
