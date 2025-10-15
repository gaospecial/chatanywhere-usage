# Dashboard 服务器逻辑

# 定义服务器逻辑
server <- function(input, output, session) {
  
  # 在 server 函数内部加载必要的工具函数
  # 注意：这些函数应该已经在 app.R 中加载了，这里只是确保它们在正确的环境中可用
  if (!exists("check_database", mode = "function")) {
    # 获取正确的项目根目录
    # 当 shinyApp 运行时，工作目录应该已经是项目根目录
    current_dir <- getwd()
    
    # 检查是否在 dashboard 目录中
    if (basename(current_dir) == "dashboard") {
      project_root <- dirname(current_dir)
      setwd(project_root)  # 切换到项目根目录
    } else {
      project_root <- current_dir
    }
    
    # 加载所有依赖
    source(file.path(project_root, "config/config.R"), local = TRUE)
    source(file.path(project_root, "config/database_setup.R"), local = TRUE)
    source(file.path(project_root, "src/database_manager.R"), local = TRUE)
    source(file.path(project_root, "src/data_collector.R"), local = TRUE)
    source(file.path(project_root, "src/scheduler.R"), local = TRUE)
    source(file.path(project_root, "dashboard/utils.R"), local = TRUE)
  }
  
  # 响应式数据
  values <- reactiveValues(
    usage_data = data.frame(),
    filtered_data = data.frame(),
    last_refresh = Sys.time(),
    scheduler_running = FALSE
  )
  
  # 初始化
  observe({
    # 初始化数据库
    db_check <- check_database()
    if (!db_check$success) {
      init_database()
    }
    
    # 加载初始数据
    load_initial_data()
    
    # 更新模型选择器
    update_model_choices()
    
    # 更新 API KEY 选择器
    update_api_key_choices()
  })
  
  # 加载初始数据
  load_initial_data <- function() {
    tryCatch({
      values$usage_data <- query_usage_data(
        start_date = Sys.Date() - 30,
        end_date = Sys.Date()
      )
      values$filtered_data <- values$usage_data
      values$last_refresh <- Sys.time()
    }, error = function(e) {
      showNotification(
        paste("加载数据失败:", e$message),
        type = "error",
        duration = 5
      )
    })
  }
  
  # 更新模型选择器
  update_model_choices <- function() {
    if (nrow(values$usage_data) > 0) {
      models <- unique(values$usage_data$model)
      choices <- c("全部" = "%")
      for (model in models) {
        choices[model] <- model
      }
      updateSelectInput(session, "model_filter", choices = choices)
    }
  }
  
  # 更新 API KEY 选择器
  update_api_key_choices <- function() {
    tryCatch({
      # 从数据库获取所有 API KEY
      api_keys <- get_api_keys_from_db()
      
      if (nrow(api_keys) > 0) {
        choices <- c("全部" = "all")
        for (i in 1:nrow(api_keys)) {
          key_name <- api_keys$key_name[i]
          display_name <- api_keys$display_name[i]
          choices[display_name] <- key_name
        }
        updateSelectInput(session, "api_key_filter", choices = choices)
      }
    }, error = function(e) {
      cat("更新API KEY选择器失败:", e$message, "\n")
    })
  }
  
  # 数据筛选
  observe({
    req(input$date_range)
    
    filtered <- values$usage_data
    
    # 日期筛选
    if (!is.null(input$date_range) && nrow(filtered) > 0) {
      time_col <- "time"
      filtered <- filtered %>%
        filter(
          as.Date(!!sym(time_col)) >= input$date_range[1],
          as.Date(!!sym(time_col)) <= input$date_range[2]
        )
    }
    
    # API KEY 筛选
    if (!is.null(input$api_key_filter) && input$api_key_filter != "all" && nrow(filtered) > 0) {
      filtered <- filtered %>%
        filter(api_key_name == input$api_key_filter)
    }
    
    # 注意：新数据结构没有model字段，所以移除模型筛选
    
    values$filtered_data <- filtered
  })
  
  # 刷新数据按钮
  observeEvent(input$refresh_data, {
    withProgress(message = "正在刷新数据...", value = 0, {
      incProgress(0.3, detail = "查询数据库...")
      
      tryCatch({
        values$usage_data <- query_usage_data(
          start_date = input$date_range[1],
          end_date = input$date_range[2]
        )
        
        incProgress(0.7, detail = "更新界面...")
        update_model_choices()
        values$last_refresh <- Sys.time()
        
        showNotification(
          "数据刷新成功！",
          type = "message",
          duration = 3
        )
        
      }, error = function(e) {
        showNotification(
          paste("刷新失败:", e$message),
          type = "error",
          duration = 5
        )
      })
    })
  })
  
  # 手动更新按钮
  observeEvent(input$manual_update, {
    withProgress(message = "正在更新数据...", value = 0, {
      incProgress(0.2, detail = "连接API...")
      
      tryCatch({
        result <- manual_update()
        
        incProgress(0.8, detail = "刷新界面...")
        
        if (result) {
          # 重新加载数据
          load_initial_data()
          update_model_choices()
          
          showNotification(
            "手动更新成功！",
            type = "message",
            duration = 3
          )
        } else {
          showNotification(
            "手动更新失败，请检查API连接！",
            type = "error",
            duration = 5
          )
        }
        
      }, error = function(e) {
        showNotification(
          paste("更新失败:", e$message),
          type = "error",
          duration = 5
        )
      })
    })
  })
  
  # === 概览页面输出 ===
  
  # 关键指标值框
  output$total_requests <- renderValueBox({
    stats <- calculate_summary_stats(values$filtered_data)
    valueBox(
      value = format_number(stats$total_requests),
      subtitle = "总请求数",
      icon = icon("paper-plane"),
      color = "blue"
    )
  })
  
  output$total_tokens <- renderValueBox({
    stats <- calculate_summary_stats(values$filtered_data)
    valueBox(
      value = format_number(stats$total_tokens),
      subtitle = "总Token数",
      icon = icon("coins"),
      color = "green"
    )
  })
  
  output$total_cost <- renderValueBox({
    stats <- calculate_summary_stats(values$filtered_data)
    valueBox(
      value = format_currency(stats$total_cost),
      subtitle = "总费用",
      icon = icon("dollar-sign"),
      color = "yellow"
    )
  })
  
  output$avg_cost <- renderValueBox({
    stats <- calculate_summary_stats(values$filtered_data)
    valueBox(
      value = format_currency(stats$avg_cost_per_request),
      subtitle = "平均费用/请求",
      icon = icon("calculator"),
      color = "red"
    )
  })
  
  # 趋势图
  output$trend_plot <- renderPlotly({
    create_daily_trend_plot(values$filtered_data)
  })
  
  # 模型分布饼图
  output$model_pie <- renderPlotly({
    create_model_distribution_plot(values$filtered_data)
  })
  
  # 最近使用记录表
  output$recent_usage <- DT::renderDataTable({
    if (nrow(values$filtered_data) > 0) {
      time_col <- "time"
      recent_data <- values$filtered_data %>%
        arrange(desc(!!sym(time_col))) %>%
        head(100)
      
      create_data_table(recent_data, page_length = 10)
    } else {
      DT::datatable(data.frame(message = "暂无数据"))
    }
  })
  
  # === 详细分析页面输出 ===
  
  # 分析图表
  output$analysis_plot <- renderPlotly({
    req(input$run_analysis)
    
    isolate({
      switch(input$analysis_type,
        "cost" = create_cost_trend_plot(values$filtered_data),
        "pattern" = create_daily_trend_plot(values$filtered_data),
        "model_comparison" = create_model_distribution_plot(values$filtered_data),
        "forecast" = {
          forecast_result <- generate_forecast(values$filtered_data, input$forecast_days)
          if (forecast_result$success) {
            # 创建预测图表
            plot_ly() %>%
              add_trace(
                data = forecast_result$forecast_data,
                x = ~date,
                y = ~predicted_cost,
                type = 'scatter',
                mode = 'lines+markers',
                name = '预测费用'
              ) %>%
              layout(
                title = "费用预测",
                xaxis = list(title = "日期"),
                yaxis = list(title = "预测费用 ($)")
              )
          } else {
            plotly_empty(forecast_result$message)
          }
        }
      )
    })
  })
  
  # 分析摘要
  output$analysis_summary <- renderText({
    req(input$run_analysis)
    
    isolate({
      stats <- calculate_summary_stats(values$filtered_data)
      
      summary_text <- paste(
        "=== 数据摘要 ===",
        paste("数据范围:", stats$date_range),
        paste("总请求数:", format_number(stats$total_requests)),
        paste("总Token数:", format_number(stats$total_tokens)),
        paste("总费用:", format_currency(stats$total_cost)),
        paste("平均Token/请求:", format_number(stats$avg_tokens_per_request)),
        paste("平均费用/请求:", format_currency(stats$avg_cost_per_request)),
        paste("使用模型数:", stats$unique_models),
        "",
        sep = "\n"
      )
      
      if (input$analysis_type == "forecast") {
        forecast_result <- generate_forecast(values$filtered_data, input$forecast_days)
        if (forecast_result$success) {
          summary_text <- paste(
            summary_text,
            "=== 预测结果 ===",
            paste("预测天数:", input$forecast_days),
            paste("预测总费用:", format_currency(forecast_result$total_predicted_cost)),
            paste("预测总Token:", format_number(forecast_result$total_predicted_tokens)),
            sep = "\n"
          )
        }
      }
      
      return(summary_text)
    })
  })
  
  # 使用时间热力图
  output$heatmap_plot <- renderPlotly({
    create_hourly_heatmap(values$filtered_data)
  })
  
  # === 数据管理页面输出 ===
  
  # 数据库状态信息框
  output$db_total_records <- renderInfoBox({
    stats <- get_database_stats()
    infoBox(
      title = "总记录数",
      value = format_number(stats$total_records),
      subtitle = "数据库记录",
      icon = icon("database"),
      color = "blue"
    )
  })
  
  output$db_last_update <- renderInfoBox({
    stats <- get_database_stats()
    last_update <- if (!is.null(stats$last_update) && stats$last_update != "1970-01-01 00:00:00") {
      format(as.POSIXct(stats$last_update), "%Y-%m-%d %H:%M")
    } else {
      "从未更新"
    }
    
    infoBox(
      title = "最后更新",
      value = last_update,
      subtitle = "数据更新时间",
      icon = icon("clock"),
      color = "green"
    )
  })
  
  output$db_size <- renderInfoBox({
    db_file <- DB_CONFIG$db_path
    size_mb <- if (file.exists(db_file)) {
      round(file.size(db_file) / 1024 / 1024, 2)
    } else {
      0
    }
    
    infoBox(
      title = "数据库大小",
      value = paste(size_mb, "MB"),
      subtitle = "存储空间",
      icon = icon("hdd"),
      color = "yellow"
    )
  })
  
  # 更新日志表
  output$update_logs <- DT::renderDataTable({
    con <- dbConnect(SQLite(), DB_CONFIG$db_path)
    
    tryCatch({
      logs <- dbGetQuery(con, "
        SELECT update_time, records_added, records_updated, status, error_message
        FROM update_logs 
        ORDER BY update_time DESC 
        LIMIT 50
      ")
      
      if (nrow(logs) > 0) {
        logs$update_time <- format(as.POSIXct(logs$update_time), "%Y-%m-%d %H:%M:%S")
      }
      
      DT::datatable(
        logs,
        options = list(
          pageLength = 10,
          scrollX = TRUE,
          dom = 'frtip'
        ),
        colnames = c("更新时间", "新增记录", "更新记录", "状态", "错误信息"),
        rownames = FALSE
      )
      
    }, error = function(e) {
      DT::datatable(data.frame(message = "无法加载更新日志"))
    }, finally = {
      dbDisconnect(con)
    })
  })
  
  # 完整数据表
  output$full_data_table <- DT::renderDataTable({
    create_data_table(values$filtered_data, page_length = 25)
  })
  
  # 数据导出
  output$download_data <- downloadHandler(
    filename = function() {
      paste0("chatanywhere_usage_", Sys.Date(), ".", input$export_format)
    },
    content = function(file) {
      export_result <- export_data(
        file,
        start_date = input$date_range[1],
        end_date = input$date_range[2],
        format = input$export_format
      )
      
      if (!export_result$success) {
        showNotification(
          paste("导出失败:", export_result$error),
          type = "error"
        )
      }
    }
  )
  
  # 数据清理
  observeEvent(input$cleanup_data, {
    showModal(modalDialog(
      title = "确认清理数据",
      paste("确定要删除", input$cleanup_days, "天前的数据吗？此操作不可撤销！"),
      footer = tagList(
        modalButton("取消"),
        actionButton("confirm_cleanup", "确认清理", class = "btn-danger")
      )
    ))
  })
  
  observeEvent(input$confirm_cleanup, {
    removeModal()
    
    withProgress(message = "正在清理数据...", value = 0, {
      result <- cleanup_old_data(input$cleanup_days)
      
      if (result$success) {
        showNotification(
          paste("清理完成，删除了", result$deleted_records, "条记录"),
          type = "message"
        )
        # 刷新数据
        load_initial_data()
      } else {
        showNotification(
          paste("清理失败:", result$error),
          type = "error"
        )
      }
    })
  })
  
  # === 系统设置页面输出 ===
  
  # 系统状态
  output$system_status <- renderText({
    scheduler_status <- check_scheduler_status()
    db_stats <- get_database_stats()
    
    status_text <- paste(
      "=== 调度器状态 ===",
      paste("运行状态:", if (scheduler_status$running) "运行中" else "已停止"),
      paste("活动任务数:", scheduler_status$tasks),
      "",
      "=== 数据库状态 ===",
      paste("总记录数:", format_number(db_stats$total_records)),
      paste("最后更新:", if (!is.null(db_stats$last_update)) db_stats$last_update else "从未更新"),
      "",
      "=== 系统信息 ===",
      paste("当前时间:", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
      paste("R版本:", R.version.string),
      sep = "\n"
    )
    
    return(status_text)
  })
  
  # 调度器控制
  observeEvent(input$start_scheduler, {
    tryCatch({
      setup_scheduler(
        interval_days = input$update_interval,
        start_immediately = TRUE
      )
      values$scheduler_running <- TRUE
      
      showNotification(
        "调度器启动成功！",
        type = "message",
        duration = 3
      )
      
    }, error = function(e) {
      showNotification(
        paste("启动调度器失败:", e$message),
        type = "error",
        duration = 5
      )
    })
  })
  
  observeEvent(input$stop_scheduler, {
    tryCatch({
      stop_scheduler()
      values$scheduler_running <- FALSE
      
      showNotification(
        "调度器已停止！",
        type = "message",
        duration = 3
      )
      
    }, error = function(e) {
      showNotification(
        paste("停止调度器失败:", e$message),
        type = "error",
        duration = 5
      )
    })
  })
  
  # API连接测试
  observeEvent(input$test_api, {
    output$api_test_result <- renderText({
      withProgress(message = "测试API连接...", value = 0, {
        start_time <- Sys.time()
        result <- test_api_connection()
        end_time <- Sys.time()
        response_time <- round(as.numeric(difftime(end_time, start_time, units = "secs")) * 1000, 2)
        
        if (result) {
          paste(
            "✓ API连接成功",
            paste("响应时间:", response_time, "ms"),
            paste("测试时间:", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
            sep = "\n"
          )
        } else {
          paste(
            "✗ API连接失败",
            paste("测试时间:", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
            sep = "\n"
          )
        }
      })
    })
  })
  
  # 数据库操作
  observeEvent(input$backup_db, {
    output$db_operation_result <- renderText({
      withProgress(message = "备份数据库...", value = 0, {
        backup_file <- backup_database()
        
        if (!is.null(backup_file) && backup_file != "") {
          paste(
            "✓ 数据库备份成功",
            paste("备份文件:", backup_file),
            paste("备份时间:", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
            sep = "\n"
          )
        } else {
          paste(
            "✗ 数据库备份失败",
            paste("备份时间:", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
            sep = "\n"
          )
        }
      })
    })
  })
  
  observeEvent(input$init_db, {
    showModal(modalDialog(
      title = "确认重新初始化数据库",
      "警告：此操作将删除所有现有数据！确定要继续吗？",
      footer = tagList(
        modalButton("取消"),
        actionButton("confirm_init_db", "确认初始化", class = "btn-danger")
      )
    ))
  })
  
  observeEvent(input$confirm_init_db, {
    removeModal()
    
    output$db_operation_result <- renderText({
      withProgress(message = "重新初始化数据库...", value = 0, {
        tryCatch({
          # 先删除现有数据库文件
          if (file.exists(DB_CONFIG$db_path)) {
            file.remove(DB_CONFIG$db_path)
          }
          
          # 重新初始化
          init_database()
          
          # 重新加载数据
          load_initial_data()
          
          paste(
            "✓ 数据库初始化成功",
            paste("初始化时间:", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
            sep = "\n"
          )
        }, error = function(e) {
          paste(
            "✗ 数据库初始化失败",
            paste("错误:", e$message),
            sep = "\n"
          )
        })
      })
    })
  })
}
