# ChatAnywhere API 用量监控 Dashboard
# 主应用文件

# 加载必要的库
suppressPackageStartupMessages({
  library(shiny)
  library(shinydashboard)
  library(DT)
  library(plotly)
  library(dplyr)
  library(tidyr)
  library(lubridate)
  library(shinycssloaders)
  library(shinyWidgets)
})

# 获取项目根目录
if (basename(getwd()) == "dashboard") {
  project_root <- dirname(getwd())
} else {
  project_root <- getwd()
}

# 加载项目模块 - 按依赖顺序加载
source(file.path(project_root, "config/config.R"), local = FALSE)
source(file.path(project_root, "config/database_setup.R"), local = FALSE)
source(file.path(project_root, "src/database_manager.R"), local = FALSE)
source(file.path(project_root, "src/data_collector.R"), local = FALSE)
source(file.path(project_root, "src/scheduler.R"), local = FALSE)
source(file.path(project_root, "dashboard/utils.R"), local = FALSE)

# 加载UI和Server
source(file.path(project_root, "dashboard/ui.R"), local = FALSE)
source(file.path(project_root, "dashboard/server.R"), local = FALSE)

# 运行应用
shinyApp(ui = ui, server = server)
