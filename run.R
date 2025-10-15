# ChatAnywhere API 用量监控系统 - 运行脚本
# 
# 此脚本用于启动Dashboard应用

cat("=== ChatAnywhere API 用量监控系统 ===\n")
cat("正在启动Dashboard...\n\n")

# 检查必要的包
required_packages <- c("shiny", "shinydashboard", "DT", "plotly", "dplyr", "lubridate")
missing_packages <- c()

for (pkg in required_packages) {
  if (!require(pkg, character.only = TRUE, quietly = TRUE)) {
    missing_packages <- c(missing_packages, pkg)
  }
}

if (length(missing_packages) > 0) {
  cat("✗ 缺少必要的包:\n")
  for (pkg in missing_packages) {
    cat("  -", pkg, "\n")
  }
  cat("\n请先运行 source('install.R') 安装必要的包。\n")
  stop("缺少必要的包")
}

# 检查API密钥
api_key <- Sys.getenv("CHATANYWHERE_API_KEY")
if (api_key == "") {
  cat("⚠️  警告: 未设置CHATANYWHERE_API_KEY环境变量\n")
  cat("Dashboard将启动，但无法获取新数据。\n")
  cat("请设置API密钥后使用手动更新功能。\n\n")
} else {
  cat("✓ API密钥已设置\n")
}

# 检查数据库
if (!file.exists("data/usage.db")) {
  cat("⚠️  数据库文件不存在，正在初始化...\n")
  source("config/database_setup.R")
  if (init_database()) {
    cat("✓ 数据库初始化成功\n")
  } else {
    cat("✗ 数据库初始化失败\n")
  }
}

# 设置工作目录（如果需要）
if (!file.exists("dashboard/app.R")) {
  stop("找不到Dashboard文件，请确保在项目根目录运行此脚本")
}

# 启动Dashboard
cat("启动Dashboard应用...\n")
cat("Dashboard将在浏览器中打开\n")
cat("如果没有自动打开，请访问显示的URL\n")
cat("按 Ctrl+C 或 Esc 停止应用\n\n")

# 加载配置
source("config/config.R")

# 运行Shiny应用
tryCatch({
  shiny::runApp(
    appDir = "dashboard",
    host = DASHBOARD_CONFIG$host,
    port = DASHBOARD_CONFIG$port,
    launch.browser = DASHBOARD_CONFIG$launch_browser
  )
}, error = function(e) {
  cat("✗ 启动Dashboard失败:", e$message, "\n")
  cat("请检查端口", DASHBOARD_CONFIG$port, "是否被占用，或尝试修改端口号。\n")
}, interrupt = function(e) {
  cat("\n\nDashboard已停止。\n")
})
