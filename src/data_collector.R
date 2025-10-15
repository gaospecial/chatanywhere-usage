# 数据收集模块
# 负责从ChatAnywhere API获取使用数据

# 加载必要的库
suppressPackageStartupMessages({
  library(httr)
  library(jsonlite)
  library(dplyr)
  library(lubridate)
})

# 加载配置
source("config/config.R")

#' 从API获取使用数据
#' @param hours 查询最近多少小时的数据，默认为配置中的值
#' @param model 模型过滤器，默认为"%"（所有模型）
#' @return 包含使用数据的data.frame，失败时返回NULL
fetch_usage_data <- function(hours = SCHEDULER_CONFIG$update_hours, model = "%") {
  
  cat("开始获取API使用数据...\n")
  cat("查询参数: hours =", hours, ", model =", model, "\n")
  
  # 准备请求
  api_url <- API_CONFIG$base_url
  
  headers <- c(
    'Authorization' = get_api_key(),
    'Content-Type' = 'application/json'
  )
  
  body <- list(
    model = model,
    hours = hours
  )
  
  start_time <- Sys.time()
  
  # 发送请求，支持重试机制
  for (attempt in 1:API_CONFIG$retry_times) {
    tryCatch({
      cat("第", attempt, "次尝试请求API...\n")
      
      res <- POST(
        url = api_url,
        body = body,
        add_headers(headers),
        encode = "json",
        timeout(API_CONFIG$timeout)
      )
      
      response_time <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
      
      if (status_code(res) >= 300) {
        cat("请求失败！状态码:", status_code(res), "\n")
        cat("服务器返回信息:\n")
        cat(content(res, 'text'), "\n")
        
        if (attempt < API_CONFIG$retry_times) {
          cat("等待", API_CONFIG$retry_delay, "秒后重试...\n")
          Sys.sleep(API_CONFIG$retry_delay)
          next
        } else {
          return(NULL)
        }
      }
      
      # 解析响应数据
      usage_data <- content(res, 'parsed')
      
      if (is.null(usage_data) || length(usage_data) == 0) {
        cat("API返回空数据\n")
        return(data.frame())
      }
      
      # 转换为data.frame
      usage_df <- bind_rows(usage_data)
      
      cat("成功获取", nrow(usage_df), "条记录\n")
      cat("API响应时间:", round(response_time, 2), "秒\n")
      
      # 数据清洗和标准化
      usage_df <- clean_usage_data(usage_df)
      
      return(usage_df)
      
    }, error = function(e) {
      cat("请求出错:", e$message, "\n")
      
      if (attempt < API_CONFIG$retry_times) {
        cat("等待", API_CONFIG$retry_delay, "秒后重试...\n")
        Sys.sleep(API_CONFIG$retry_delay)
      } else {
        cat("所有重试都失败了\n")
        return(NULL)
      }
    })
  }
  
  return(NULL)
}

#' 清洗和标准化使用数据
#' @param raw_data 原始API返回的数据
#' @return 清洗后的data.frame
clean_usage_data <- function(raw_data) {
  
  if (nrow(raw_data) == 0) {
    return(data.frame())
  }
  
  cat("开始清洗数据...\n")
  
  # 确保必要的列存在
  required_cols <- c("timestamp", "model", "tokens", "cost")
  missing_cols <- setdiff(required_cols, names(raw_data))
  
  if (length(missing_cols) > 0) {
    cat("警告: 缺少必要的列:", paste(missing_cols, collapse = ", "), "\n")
    return(data.frame())
  }
  
  # 数据类型转换和清洗
  cleaned_data <- raw_data %>%
    mutate(
      # 时间戳处理
      timestamp = case_when(
        is.character(timestamp) ~ as.POSIXct(timestamp, tz = "UTC"),
        is.numeric(timestamp) ~ as.POSIXct(timestamp, origin = "1970-01-01", tz = "UTC"),
        TRUE ~ timestamp
      ),
      
      # 确保数值类型
      tokens = as.integer(tokens),
      cost = as.numeric(cost),
      
      # 处理可选字段
      prompt_tokens = if("prompt_tokens" %in% names(raw_data)) as.integer(prompt_tokens) else 0L,
      completion_tokens = if("completion_tokens" %in% names(raw_data)) as.integer(completion_tokens) else 0L,
      
      # 生成request_id（如果不存在）
      request_id = if("request_id" %in% names(raw_data)) {
        request_id
      } else {
        paste0("req_", format(timestamp, "%Y%m%d_%H%M%S"), "_", row_number())
      }
    ) %>%
    
    # 过滤无效数据
    filter(
      !is.na(timestamp),
      !is.na(tokens),
      !is.na(cost),
      tokens >= 0,
      cost >= 0
    ) %>%
    
    # 去重（基于request_id）
    distinct(request_id, .keep_all = TRUE) %>%
    
    # 排序
    arrange(timestamp)
  
  cat("数据清洗完成，有效记录:", nrow(cleaned_data), "条\n")
  
  # 数据质量检查
  if (nrow(cleaned_data) > 0) {
    cat("时间范围:", min(cleaned_data$timestamp), "到", max(cleaned_data$timestamp), "\n")
    cat("模型分布:\n")
    model_summary <- cleaned_data %>% 
      count(model, sort = TRUE) %>%
      head(5)
    print(model_summary)
  }
  
  return(cleaned_data)
}

#' 获取增量数据
#' 只获取自上次更新以来的新数据
#' @param last_update_time 上次更新时间
#' @return 新的使用数据
fetch_incremental_data <- function(last_update_time = NULL) {
  
  if (is.null(last_update_time)) {
    # 如果没有指定时间，获取配置的默认时间范围
    hours <- SCHEDULER_CONFIG$update_hours
  } else {
    # 计算从上次更新到现在的小时数
    hours <- as.numeric(difftime(Sys.time(), last_update_time, units = "hours"))
    hours <- ceiling(hours) + 1  # 增加1小时缓冲
  }
  
  cat("获取增量数据，时间范围:", hours, "小时\n")
  
  return(fetch_usage_data(hours = hours))
}

#' 验证数据完整性
#' @param data 要验证的数据
#' @return 验证结果列表
validate_data <- function(data) {
  
  validation_result <- list(
    is_valid = TRUE,
    errors = c(),
    warnings = c(),
    summary = list()
  )
  
  if (is.null(data) || nrow(data) == 0) {
    validation_result$is_valid <- FALSE
    validation_result$errors <- c(validation_result$errors, "数据为空")
    return(validation_result)
  }
  
  # 检查必要字段
  required_fields <- c("timestamp", "model", "tokens", "cost", "request_id")
  missing_fields <- setdiff(required_fields, names(data))
  
  if (length(missing_fields) > 0) {
    validation_result$is_valid <- FALSE
    validation_result$errors <- c(validation_result$errors, 
                                  paste("缺少必要字段:", paste(missing_fields, collapse = ", ")))
  }
  
  # 检查数据质量
  if (any(is.na(data$timestamp))) {
    validation_result$warnings <- c(validation_result$warnings, "存在无效时间戳")
  }
  
  if (any(data$tokens < 0, na.rm = TRUE)) {
    validation_result$warnings <- c(validation_result$warnings, "存在负数token值")
  }
  
  if (any(data$cost < 0, na.rm = TRUE)) {
    validation_result$warnings <- c(validation_result$warnings, "存在负数cost值")
  }
  
  # 检查重复数据
  duplicate_count <- sum(duplicated(data$request_id))
  if (duplicate_count > 0) {
    validation_result$warnings <- c(validation_result$warnings, 
                                    paste("存在", duplicate_count, "条重复记录"))
  }
  
  # 生成摘要
  validation_result$summary <- list(
    total_records = nrow(data),
    unique_models = length(unique(data$model)),
    total_tokens = sum(data$tokens, na.rm = TRUE),
    total_cost = sum(data$cost, na.rm = TRUE),
    time_range = if(nrow(data) > 0) {
      list(
        start = min(data$timestamp, na.rm = TRUE),
        end = max(data$timestamp, na.rm = TRUE)
      )
    } else {
      NULL
    }
  )
  
  return(validation_result)
}

#' 测试API连接
test_api_connection <- function() {
  cat("测试API连接...\n")
  
  tryCatch({
    # 获取少量数据进行测试
    test_data <- fetch_usage_data(hours = 1)
    
    if (is.null(test_data)) {
      cat("API连接测试失败\n")
      return(FALSE)
    }
    
    cat("API连接测试成功\n")
    return(TRUE)
    
  }, error = function(e) {
    cat("API连接测试出错:", e$message, "\n")
    return(FALSE)
  })
}
