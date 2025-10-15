# Dashboard UI界面

# 加载必要的库
library(shinydashboard)
library(shinycssloaders)
library(plotly)
library(DT)

# 定义UI
ui <- dashboardPage(
  
  # 页面头部
  dashboardHeader(
    title = "ChatAnywhere API 用量监控",
    titleWidth = 300
  ),
  
  # 侧边栏
  dashboardSidebar(
    width = 250,
    sidebarMenu(
      menuItem("概览", tabName = "overview", icon = icon("dashboard")),
      menuItem("详细分析", tabName = "analysis", icon = icon("chart-line")),
      menuItem("数据管理", tabName = "data", icon = icon("database")),
      menuItem("系统设置", tabName = "settings", icon = icon("cog")),
      
      # 日期范围选择器
      br(),
      h4("数据筛选", style = "color: white; margin-left: 15px;"),
      
      div(style = "margin-left: 15px; margin-right: 15px;",
        dateRangeInput(
          "date_range",
          "选择日期范围:",
          start = Sys.Date() - 30,
          end = Sys.Date(),
          format = "yyyy-mm-dd",
          language = "zh-CN"
        )
      ),
      
      # API KEY 选择器
      div(style = "margin-left: 15px; margin-right: 15px;",
        selectInput(
          "api_key_filter",
          "选择 API KEY:",
          choices = c("全部" = "all"),
          selected = "all",
          multiple = FALSE
        )
      ),
      
      # 模型选择器
      div(style = "margin-left: 15px; margin-right: 15px;",
        selectInput(
          "model_filter",
          "选择模型:",
          choices = c("全部" = "%"),
          selected = "%",
          multiple = FALSE
        )
      ),
      
      # 刷新按钮
      br(),
      actionButton(
        "refresh_data",
        "刷新数据",
        icon = icon("refresh"),
        class = "btn-primary",
        style = "margin-left: 15px; margin-bottom: 10px;"
      ),
      
      # 手动更新按钮
      actionButton(
        "manual_update",
        "手动更新",
        icon = icon("download"),
        class = "btn-warning",
        style = "margin-left: 15px; margin-bottom: 10px;"
      )
    )
  ),
  
  # 主体内容
  dashboardBody(
    
    # 自定义CSS
    tags$head(
      tags$style(HTML("
        .content-wrapper, .right-side {
          background-color: #f4f4f4;
        }
        .small-box .icon-large {
          font-size: 60px;
        }
        .nav-tabs-custom > .nav-tabs > li.active {
          border-top-color: #3c8dbc;
        }
        .box.box-solid.box-primary > .box-header {
          background: #3c8dbc;
          background-color: #3c8dbc;
        }
        .box.box-solid.box-primary {
          border: 1px solid #3c8dbc;
        }
      "))
    ),
    
    # 页面内容
    tabItems(
      
      # 概览页面
      tabItem(
        tabName = "overview",
        
        # 第一行：关键指标
        fluidRow(
          valueBoxOutput("total_requests", width = 3),
          valueBoxOutput("total_tokens", width = 3),
          valueBoxOutput("total_cost", width = 3),
          valueBoxOutput("avg_cost", width = 3)
        ),
        
        # 第二行：趋势图表
        fluidRow(
          box(
            title = "使用趋势", 
            status = "primary", 
            solidHeader = TRUE,
            width = 8,
            withSpinner(plotlyOutput("trend_plot", height = "400px"))
          ),
          
          box(
            title = "模型分布", 
            status = "primary", 
            solidHeader = TRUE,
            width = 4,
            withSpinner(plotlyOutput("model_pie", height = "400px"))
          )
        ),
        
        # 第三行：详细信息
        fluidRow(
          box(
            title = "最近使用记录", 
            status = "primary", 
            solidHeader = TRUE,
            width = 12,
            withSpinner(DT::dataTableOutput("recent_usage"))
          )
        )
      ),
      
      # 详细分析页面
      tabItem(
        tabName = "analysis",
        
        # 分析选项
        fluidRow(
          box(
            title = "分析选项", 
            status = "primary", 
            solidHeader = TRUE,
            width = 12,
            
            fluidRow(
              column(3,
                selectInput(
                  "analysis_type",
                  "分析类型:",
                  choices = list(
                    "成本分析" = "cost",
                    "使用模式" = "pattern",
                    "模型对比" = "model_comparison",
                    "预测分析" = "forecast"
                  ),
                  selected = "cost"
                )
              ),
              
              column(3,
                selectInput(
                  "time_granularity",
                  "时间粒度:",
                  choices = list(
                    "按小时" = "hour",
                    "按天" = "day",
                    "按周" = "week",
                    "按月" = "month"
                  ),
                  selected = "day"
                )
              ),
              
              column(3,
                numericInput(
                  "forecast_days",
                  "预测天数:",
                  value = 7,
                  min = 1,
                  max = 30
                )
              ),
              
              column(3,
                br(),
                actionButton(
                  "run_analysis",
                  "运行分析",
                  icon = icon("play"),
                  class = "btn-success"
                )
              )
            )
          )
        ),
        
        # 分析结果
        fluidRow(
          box(
            title = "分析结果", 
            status = "primary", 
            solidHeader = TRUE,
            width = 8,
            withSpinner(plotlyOutput("analysis_plot", height = "500px"))
          ),
          
          box(
            title = "统计摘要", 
            status = "info", 
            solidHeader = TRUE,
            width = 4,
            withSpinner(verbatimTextOutput("analysis_summary"))
          )
        ),
        
        # 使用模式热力图
        fluidRow(
          box(
            title = "使用时间热力图", 
            status = "primary", 
            solidHeader = TRUE,
            width = 12,
            withSpinner(plotlyOutput("heatmap_plot", height = "400px"))
          )
        )
      ),
      
      # 数据管理页面
      tabItem(
        tabName = "data",
        
        # 数据库状态
        fluidRow(
          infoBoxOutput("db_total_records", width = 4),
          infoBoxOutput("db_last_update", width = 4),
          infoBoxOutput("db_size", width = 4)
        ),
        
        # 数据操作
        fluidRow(
          box(
            title = "数据操作", 
            status = "primary", 
            solidHeader = TRUE,
            width = 6,
            
            h4("数据导出"),
            fluidRow(
              column(6,
                selectInput(
                  "export_format",
                  "导出格式:",
                  choices = list("CSV" = "csv", "JSON" = "json"),
                  selected = "csv"
                )
              ),
              column(6,
                br(),
                downloadButton(
                  "download_data",
                  "导出数据",
                  icon = icon("download"),
                  class = "btn-primary"
                )
              )
            ),
            
            br(),
            h4("数据清理"),
            fluidRow(
              column(6,
                numericInput(
                  "cleanup_days",
                  "保留天数:",
                  value = 365,
                  min = 30,
                  max = 1095
                )
              ),
              column(6,
                br(),
                actionButton(
                  "cleanup_data",
                  "清理旧数据",
                  icon = icon("trash"),
                  class = "btn-warning"
                )
              )
            )
          ),
          
          box(
            title = "更新日志", 
            status = "info", 
            solidHeader = TRUE,
            width = 6,
            withSpinner(DT::dataTableOutput("update_logs"))
          )
        ),
        
        # 完整数据表
        fluidRow(
          box(
            title = "完整数据", 
            status = "primary", 
            solidHeader = TRUE,
            width = 12,
            withSpinner(DT::dataTableOutput("full_data_table"))
          )
        )
      ),
      
      # 系统设置页面
      tabItem(
        tabName = "settings",
        
        # 调度器设置
        fluidRow(
          box(
            title = "调度器设置", 
            status = "primary", 
            solidHeader = TRUE,
            width = 6,
            
            h4("自动更新配置"),
            fluidRow(
              column(6,
                numericInput(
                  "update_interval",
                  "更新间隔(天):",
                  value = 7,
                  min = 1,
                  max = 30
                )
              ),
              column(6,
                numericInput(
                  "query_hours",
                  "查询时间范围(小时):",
                  value = 168,
                  min = 1,
                  max = 720
                )
              )
            ),
            
            fluidRow(
              column(6,
                actionButton(
                  "start_scheduler",
                  "启动调度器",
                  icon = icon("play"),
                  class = "btn-success"
                )
              ),
              column(6,
                actionButton(
                  "stop_scheduler",
                  "停止调度器",
                  icon = icon("stop"),
                  class = "btn-danger"
                )
              )
            )
          ),
          
          box(
            title = "系统状态", 
            status = "info", 
            solidHeader = TRUE,
            width = 6,
            withSpinner(verbatimTextOutput("system_status"))
          )
        ),
        
        # API配置
        fluidRow(
          box(
            title = "API配置", 
            status = "warning", 
            solidHeader = TRUE,
            width = 6,
            
            h4("连接测试"),
            actionButton(
              "test_api",
              "测试API连接",
              icon = icon("plug"),
              class = "btn-info"
            ),
            
            br(), br(),
            verbatimTextOutput("api_test_result")
          ),
          
          box(
            title = "数据库配置", 
            status = "warning", 
            solidHeader = TRUE,
            width = 6,
            
            h4("数据库操作"),
            fluidRow(
              column(6,
                actionButton(
                  "backup_db",
                  "备份数据库",
                  icon = icon("save"),
                  class = "btn-info"
                )
              ),
              column(6,
                actionButton(
                  "init_db",
                  "重新初始化",
                  icon = icon("database"),
                  class = "btn-warning"
                )
              )
            ),
            
            br(),
            verbatimTextOutput("db_operation_result")
          )
        )
      )
    )
  )
)
