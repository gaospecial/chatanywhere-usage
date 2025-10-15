# 调试API响应数据结构

# 加载必要的库
suppressPackageStartupMessages({
  library(httr)
  library(jsonlite)
})

# 加载配置
source("config/config.R")

cat("=== 调试ChatAnywhere API响应 ===\n\n")

# 准备请求
api_url <- API_CONFIG$base_url
cat("API URL:", api_url, "\n")

headers <- c(
  'Authorization' = get_api_key(),
  'Content-Type' = 'application/json'
)

body <- list(
  model = "%",
  hours = 24
)

cat("请求参数:\n")
cat("  model:", body$model, "\n")
cat("  hours:", body$hours, "\n\n")

# 发送请求
cat("发送API请求...\n")
res <- POST(
  url = api_url,
  body = body,
  add_headers(headers),
  encode = "json",
  timeout(30)
)

cat("响应状态码:", status_code(res), "\n")

if (status_code(res) >= 300) {
  cat("请求失败！\n")
  cat("响应内容:\n")
  cat(content(res, 'text'), "\n")
} else {
  cat("请求成功！\n\n")
  
  # 获取原始响应
  raw_response <- content(res, 'text')
  cat("原始响应内容:\n")
  cat(raw_response, "\n\n")
  
  # 解析JSON
  parsed_data <- content(res, 'parsed')
  
  cat("解析后的数据结构:\n")
  cat("数据类型:", class(parsed_data), "\n")
  cat("数据长度:", length(parsed_data), "\n")
  
  if (is.list(parsed_data)) {
    cat("顶层字段:\n")
    print(names(parsed_data))
    
    # 如果是列表，检查第一个元素
    if (length(parsed_data) > 0) {
      cat("\n第一个元素的结构:\n")
      first_item <- parsed_data[[1]]
      if (is.list(first_item)) {
        cat("第一个元素的字段:\n")
        print(names(first_item))
        cat("\n第一个元素的内容:\n")
        print(first_item)
      } else {
        cat("第一个元素不是列表，内容:\n")
        print(first_item)
      }
    }
    
    # 检查是否有data字段
    if ("data" %in% names(parsed_data)) {
      cat("\n检查data字段:\n")
      data_field <- parsed_data$data
      cat("data字段类型:", class(data_field), "\n")
      cat("data字段长度:", length(data_field), "\n")
      
      if (length(data_field) > 0) {
        cat("data字段第一个元素:\n")
        print(data_field[[1]])
      }
    }
    
    # 检查是否有usage字段
    if ("usage" %in% names(parsed_data)) {
      cat("\n检查usage字段:\n")
      usage_field <- parsed_data$usage
      cat("usage字段类型:", class(usage_field), "\n")
      print(usage_field)
    }
  }
}

cat("\n=== 调试完成 ===\n")
