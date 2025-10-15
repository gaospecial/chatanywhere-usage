# ChatAnywhere API 用量监控 Dashboard
# 主应用文件

# 加载必要的库
suppressPackageStartupMessages({
  library(shiny)
  library(shinydashboard)
  library(DT)
  library(plotly)
  library(dplyr)
  library(lubridate)
  library(shinycssloaders)
  library(shinyWidgets)
})

# 加载项目模块
source("../config/config.R")
source("../src/database_manager.R")
source("../src/data_collector.R")
source("../src/scheduler.R")
source("utils.R")

# 加载UI和Server
source("ui.R")
source("server.R")

# 运行应用
shinyApp(ui = ui, server = server)
