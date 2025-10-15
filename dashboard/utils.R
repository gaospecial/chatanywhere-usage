# Dashboard 工具函数

#' 格式化数字显示
#' @param x 数字
#' @param digits 小数位数
#' @return 格式化后的字符串
format_number <- function(x, digits = 2) {
  if (is.na(x) || is.null(x)) return("0")
  
  if (x >= 1e9) {
    return(paste0(round(x / 1e9, digits), "B"))
  } else if (x >= 1e6) {
    return(paste0(round(x / 1e6, digits), "M"))
  } else if (x >= 1e3) {
    return(paste0(round(x / 1e3, digits), "K"))
  } else {
    return(format(round(x, digits), big.mark = ","))
  }
}

#' 格式化货币显示
#' @param x 金额
#' @param currency 货币符号
#' @return 格式化后的字符串
format_currency <- function(x, currency = "$") {
  if (is.na(x) || is.null(x)) return(paste0(currency, "0.00"))
  return(paste0(currency, format(round(x, 2), nsmall = 2, big.mark = ",")))
}

#' 创建值框
#' @param value 值
#' @param subtitle 副标题
#' @param icon 图标
#' @param color 颜色
#' @return valueBox对象
create_value_box <- function(value, subtitle, icon, color = "blue") {
  valueBox(
    value = value,
    subtitle = subtitle,
    icon = icon(icon),
    color = color,
    width = 3
  )
}

#' 创建信息框
#' @param title 标题
#' @param value 值
#' @param subtitle 副标题
#' @param icon 图标
#' @param color 颜色
#' @param fill 是否填充
#' @return infoBox对象
create_info_box <- function(title, value, subtitle = NULL, icon, color = "blue", fill = FALSE) {
  infoBox(
    title = title,
    value = value,
    subtitle = subtitle,
    icon = icon(icon),
    color = color,
    fill = fill,
    width = 4
  )
}

#' 生成每日使用趋势图
#' @param data 使用数据
#' @return plotly图表
create_daily_trend_plot <- function(data) {
  
  if (nrow(data) == 0) {
    return(plotly_empty("暂无数据"))
  }
  
  # 按日期聚合数据
  daily_data <- data %>%
    mutate(date = as.Date(time)) %>%
    group_by(date) %>%
    summarise(
      total_tokens = sum(total_tokens, na.rm = TRUE),
      total_cost = sum(cost, na.rm = TRUE),
      requests = sum(request_count, na.rm = TRUE),
      .groups = 'drop'
    ) %>%
    arrange(date)
  
  # 创建双轴图表
  p <- plot_ly(daily_data, x = ~date) %>%
    add_trace(
      y = ~total_tokens,
      type = 'scatter',
      mode = 'lines+markers',
      name = 'Token数量',
      line = list(color = '#1f77b4'),
      marker = list(color = '#1f77b4'),
      yaxis = 'y'
    ) %>%
    add_trace(
      y = ~total_cost,
      type = 'scatter',
      mode = 'lines+markers',
      name = '费用',
      line = list(color = '#ff7f0e'),
      marker = list(color = '#ff7f0e'),
      yaxis = 'y2'
    ) %>%
    layout(
      title = list(text = "每日使用趋势", font = list(size = 16)),
      xaxis = list(title = "日期"),
      yaxis = list(
        title = "Token数量",
        side = 'left',
        color = '#1f77b4'
      ),
      yaxis2 = list(
        title = "费用 ($)",
        side = 'right',
        overlaying = 'y',
        color = '#ff7f0e'
      ),
      legend = list(x = 0.02, y = 0.98),
      hovermode = 'x unified'
    )
  
  return(p)
}

#' 生成Token类型分布饼图
#' @param data 使用数据
#' @return plotly图表
create_model_distribution_plot <- function(data) {
  
  if (nrow(data) == 0) {
    return(plotly_empty("暂无数据"))
  }
  
  # 按Token类型聚合数据（由于没有model字段，改为显示Token类型分布）
  token_data <- data.frame(
    type = c("Prompt Tokens", "Completion Tokens"),
    tokens = c(
      sum(data$prompt_tokens, na.rm = TRUE),
      sum(data$completion_tokens, na.rm = TRUE)
    )
  ) %>%
    filter(tokens > 0)
  
  if (nrow(token_data) == 0) {
    return(plotly_empty("暂无Token数据"))
  }
  
  # 创建饼图
  p <- plot_ly(
    token_data,
    labels = ~type,
    values = ~tokens,
    type = 'pie',
    textinfo = 'label+percent',
    textposition = 'outside',
    hovertemplate = paste(
      "<b>%{label}</b><br>",
      "Token数量: %{value:,}<br>",
      "占比: %{percent}<br>",
      "<extra></extra>"
    )
  ) %>%
    layout(
      title = list(text = "Token类型分布", font = list(size = 16)),
      showlegend = TRUE,
      legend = list(orientation = "v", x = 1.02, y = 0.5)
    )
  
  return(p)
}

#' 生成小时使用热力图
#' @param data 使用数据
#' @return plotly图表
create_hourly_heatmap <- function(data) {
  
  if (nrow(data) == 0) {
    return(plotly_empty("暂无数据"))
  }
  
  # 按小时和星期聚合数据
  hourly_data <- data %>%
    mutate(
      hour = hour(as.POSIXct(time)),
      weekday = wday(as.POSIXct(time), label = TRUE, abbr = FALSE)
    ) %>%
    group_by(weekday, hour) %>%
    summarise(
      total_requests = sum(request_count, na.rm = TRUE),
      .groups = 'drop'
    ) %>%
    tidyr::complete(weekday, hour = 0:23, fill = list(total_requests = 0))
  
  # 创建热力图
  p <- plot_ly(
    hourly_data,
    x = ~hour,
    y = ~weekday,
    z = ~total_requests,
    type = 'heatmap',
    colorscale = 'Blues',
    hovertemplate = paste(
      "<b>%{y}</b><br>",
      "时间: %{x}:00<br>",
      "请求数: %{z}<br>",
      "<extra></extra>"
    )
  ) %>%
    layout(
      title = list(text = "使用时间热力图", font = list(size = 16)),
      xaxis = list(title = "小时"),
      yaxis = list(title = "星期")
    )
  
  return(p)
}

#' 生成成本趋势图
#' @param data 使用数据
#' @return plotly图表
create_cost_trend_plot <- function(data) {
  
  if (nrow(data) == 0) {
    return(plotly_empty("暂无数据"))
  }
  
  # 按日期聚合数据并计算累计成本
  cost_data <- data %>%
    mutate(date = as.Date(time)) %>%
    group_by(date) %>%
    summarise(
      daily_cost = sum(cost, na.rm = TRUE),
      .groups = 'drop'
    ) %>%
    arrange(date) %>%
    mutate(
      cumulative_cost = cumsum(daily_cost)
    )
  
  # 创建成本趋势图
  p <- plot_ly(cost_data, x = ~date) %>%
    add_trace(
      y = ~daily_cost,
      type = 'bar',
      name = '每日费用',
      marker = list(color = '#2ca02c'),
      yaxis = 'y'
    ) %>%
    add_trace(
      y = ~cumulative_cost,
      type = 'scatter',
      mode = 'lines',
      name = '累计费用',
      line = list(color = '#d62728', width = 3),
      yaxis = 'y2'
    ) %>%
    layout(
      title = list(text = "费用趋势分析", font = list(size = 16)),
      xaxis = list(title = "日期"),
      yaxis = list(
        title = "每日费用 ($)",
        side = 'left',
        color = '#2ca02c'
      ),
      yaxis2 = list(
        title = "累计费用 ($)",
        side = 'right',
        overlaying = 'y',
        color = '#d62728'
      ),
      legend = list(x = 0.02, y = 0.98),
      hovermode = 'x unified'
    )
  
  return(p)
}

#' 创建空的plotly图表
#' @param message 显示消息
#' @return plotly图表
plotly_empty <- function(message = "暂无数据") {
  plot_ly() %>%
    add_annotations(
      text = message,
      x = 0.5,
      y = 0.5,
      xref = "paper",
      yref = "paper",
      showarrow = FALSE,
      font = list(size = 16, color = "gray")
    ) %>%
    layout(
      xaxis = list(showgrid = FALSE, showticklabels = FALSE, zeroline = FALSE),
      yaxis = list(showgrid = FALSE, showticklabels = FALSE, zeroline = FALSE)
    )
}

#' 生成数据表格
#' @param data 数据
#' @param page_length 每页显示行数
#' @return DT表格
create_data_table <- function(data, page_length = 10) {
  
  if (nrow(data) == 0) {
    return(DT::datatable(
      data.frame(message = "暂无数据"),
      options = list(
        dom = 't',
        ordering = FALSE
      )
    ))
  }
  
  # 格式化数据
  display_data <- data %>%
    mutate(
      formatted_time = format(as.POSIXct(time), "%Y-%m-%d %H:%M:%S"),
      formatted_cost = paste0("$", format(round(cost, 4), nsmall = 4))
    ) %>%
    select(
      时间 = formatted_time,
      总Token数 = total_tokens,
      Prompt_Tokens = prompt_tokens,
      Completion_Tokens = completion_tokens,
      请求数 = request_count,
      费用 = formatted_cost
    )
  
  DT::datatable(
    display_data,
    options = list(
      pageLength = page_length,
      scrollX = TRUE,
      dom = 'Bfrtip',
      buttons = c('copy', 'csv', 'excel'),
      language = list(
        search = "搜索:",
        lengthMenu = "显示 _MENU_ 条记录",
        info = "显示第 _START_ 到 _END_ 条记录，共 _TOTAL_ 条"
      )
    ),
    extensions = 'Buttons',
    rownames = FALSE
  )
}

#' 计算统计摘要
#' @param data 使用数据
#' @return 统计摘要列表
calculate_summary_stats <- function(data) {
  
  if (nrow(data) == 0) {
    return(list(
      total_requests = 0,
      total_tokens = 0,
      total_cost = 0,
      avg_tokens_per_request = 0,
      avg_cost_per_request = 0,
      unique_models = 0,
      date_range = "无数据"
    ))
  }
  
  summary_stats <- list(
    total_requests = sum(data$request_count, na.rm = TRUE),
    total_tokens = sum(data$total_tokens, na.rm = TRUE),
    total_cost = sum(data$cost, na.rm = TRUE),
    avg_tokens_per_request = round(sum(data$total_tokens, na.rm = TRUE) / sum(data$request_count, na.rm = TRUE), 0),
    avg_cost_per_request = round(sum(data$cost, na.rm = TRUE) / sum(data$request_count, na.rm = TRUE), 4),
    unique_models = 1,  # 新数据结构没有model字段
    date_range = paste(
      format(min(as.POSIXct(data$time), na.rm = TRUE), "%Y-%m-%d"),
      "至",
      format(max(as.POSIXct(data$time), na.rm = TRUE), "%Y-%m-%d")
    )
  )
  
  return(summary_stats)
}

#' 检查数据库连接和状态
#' @return 数据库状态信息
check_database <- function() {
  tryCatch({
    # 检查数据库文件是否存在
    db_path <- "data/usage.db"
    if (!file.exists(db_path)) {
      return(list(
        success = FALSE,
        message = "数据库文件不存在"
      ))
    }
    
    # 连接数据库
    con <- RSQLite::dbConnect(RSQLite::SQLite(), db_path)
    on.exit(RSQLite::dbDisconnect(con))
    
    # 检查表是否存在
    tables <- RSQLite::dbListTables(con)
    required_tables <- c("usage_records", "system_config", "update_logs")
    
    missing_tables <- setdiff(required_tables, tables)
    if (length(missing_tables) > 0) {
      return(list(
        success = FALSE,
        message = paste("缺少数据表:", paste(missing_tables, collapse = ", "))
      ))
    }
    
    # 检查记录数
    record_count <- RSQLite::dbGetQuery(con, "SELECT COUNT(*) as count FROM usage_records")$count
    
    return(list(
      success = TRUE,
      message = "数据库连接正常",
      record_count = record_count,
      tables = tables
    ))
    
  }, error = function(e) {
    return(list(
      success = FALSE,
      message = paste("数据库检查失败:", e$message)
    ))
  })
}

#' 生成预测分析
#' @param data 历史数据
#' @param days_ahead 预测天数
#' @return 预测结果
generate_forecast <- function(data, days_ahead = 7) {
  
  if (nrow(data) < 7) {
    return(list(
      success = FALSE,
      message = "数据不足，无法进行预测"
    ))
  }
  
  tryCatch({
    # 按日期聚合数据
    daily_data <- data %>%
      mutate(date = as.Date(time)) %>%
      group_by(date) %>%
      summarise(
        daily_cost = sum(cost, na.rm = TRUE),
        daily_tokens = sum(total_tokens, na.rm = TRUE),
        .groups = 'drop'
      ) %>%
      arrange(date)
    
    # 简单线性趋势预测
    days_seq <- seq_len(nrow(daily_data))
    
    # 成本预测
    cost_model <- lm(daily_cost ~ days_seq, data = daily_data)
    future_days <- (nrow(daily_data) + 1):(nrow(daily_data) + days_ahead)
    predicted_costs <- predict(cost_model, newdata = data.frame(days_seq = future_days))
    
    # Token预测
    token_model <- lm(daily_tokens ~ days_seq, data = daily_data)
    predicted_tokens <- predict(token_model, newdata = data.frame(days_seq = future_days))
    
    # 生成预测日期
    last_date <- max(daily_data$date)
    future_dates <- seq(from = last_date + 1, length.out = days_ahead, by = "day")
    
    forecast_data <- data.frame(
      date = future_dates,
      predicted_cost = pmax(predicted_costs, 0),  # 确保非负
      predicted_tokens = pmax(predicted_tokens, 0)  # 确保非负
    )
    
    return(list(
      success = TRUE,
      forecast_data = forecast_data,
      total_predicted_cost = sum(forecast_data$predicted_cost),
      total_predicted_tokens = sum(forecast_data$predicted_tokens)
    ))
    
  }, error = function(e) {
    return(list(
      success = FALSE,
      message = paste("预测失败:", e$message)
    ))
  })
}
