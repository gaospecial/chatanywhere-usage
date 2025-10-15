# ChatAnywhere 多API KEY使用量监控

本项目已支持同时监控多个 ChatAnywhere API KEY 的使用量。

## 🎯 新功能

- ✅ 自动识别并查询 .Rprofile 中配置的所有 API KEY
- ✅ 按 API KEY 分别存储和统计使用数据
- ✅ 支持查看每个 API KEY 的详细使用情况
- ✅ 数据库支持多 KEY 查询和统计

## 📋 配置说明

### 1. 配置 API KEY

在项目根目录的 `.Rprofile` 文件中配置所有 API KEY：

```r
# 订单1的KEY
Sys.setenv(CHATANYWHERE_API_KEY_1 = "sk-xxx...")

# 订单2的KEY
Sys.setenv(CHATANYWHERE_API_KEY_2 = "sk-yyy...")

# 订单3的KEY（可以有多个）
Sys.setenv(CHATANYWHERE_API_KEY_3 = "sk-zzz...")
Sys.setenv(CHATANYWHERE_API_KEY_4 = "sk-www...")

# 默认KEY（可选）
Sys.setenv(CHATANYWHERE_API_KEY = "sk-xxx...")
```

**注意：**
- 变量名必须以 `CHATANYWHERE_API_KEY` 开头
- 支持带编号的变量名，如 `CHATANYWHERE_API_KEY_1`, `CHATANYWHERE_API_KEY_2` 等
- 系统会自动去重，相同的 KEY 值只会查询一次

### 2. 初始化数据库

首次使用或数据库结构变更后，需要重新初始化数据库：

```bash
# 删除旧数据库（如果需要）
rm data/usage.db

# 初始化新数据库
Rscript -e "source('config/config.R'); source('config/database_setup.R'); init_database()"
```

## 🚀 使用方法

### 方法1：使用便捷脚本

项目提供了一个便捷的数据收集脚本：

```bash
# 收集所有 API KEY 的数据（最近30天）
Rscript collect_all_keys_data.R
```

### 方法2：在 R 中手动运行

```r
# 加载必要的模块
source("config/config.R")
source("src/data_collector.R")
source("src/database_manager.R")

# 查看所有配置的 API KEY
all_keys <- get_all_api_keys()

# 收集所有 KEY 的数据（最近24小时）
usage_data <- fetch_usage_data_all(hours = 24)

# 保存到数据库
save_usage_data(usage_data)

# 查看统计信息
stats <- get_stats_by_api_key()
print(stats)
```

### 方法3：查询特定 KEY 的数据

```r
# 查看所有 KEY 的汇总统计
all_stats <- get_stats_by_api_key()

# 查看特定 KEY 的统计（例如 KEY_1）
key1_stats <- get_stats_by_api_key("1")
```

## 📊 数据库结构

### usage_records 表（使用记录）

| 字段 | 类型 | 说明 |
|------|------|------|
| id | INTEGER | 主键 |
| api_key_name | TEXT | API KEY 名称（如 "1", "2", "default"） |
| time | DATETIME | 时间戳 |
| prompt_tokens | INTEGER | 输入 tokens |
| completion_tokens | INTEGER | 输出 tokens |
| total_tokens | INTEGER | 总 tokens |
| request_count | INTEGER | 请求数 |
| cost | REAL | 费用 |

### api_keys 表（API KEY 信息）

| 字段 | 类型 | 说明 |
|------|------|------|
| id | INTEGER | 主键 |
| key_name | TEXT | KEY 名称 |
| display_name | TEXT | 显示名称 |
| is_active | INTEGER | 是否激活 |

## 📈 查询示例

### 获取所有 KEY 的总使用量

```r
stats <- get_stats_by_api_key()
print(stats)
```

输出示例：
```
  api_key_name record_count total_tokens total_cost earliest_time       latest_time
1            1            8     29957882     464.75 2025-10-14 17:00:00 2025-10-15 15:00:00
2            2            0            0       0.00 NA                  NA
3            3            1         4054       0.15 2025-10-14 20:00:00 2025-10-14 20:00:00
```

### 按日期范围查询

```r
# 查询特定日期范围的数据
start_date <- as.POSIXct("2025-10-01")
end_date <- as.POSIXct("2025-10-15")

data <- query_usage_data(start_date = start_date, end_date = end_date)
```

## 🔄 自动更新

可以使用 cron 或 Windows 任务计划程序定期运行数据收集脚本：

```bash
# 每天凌晨2点运行
0 2 * * * cd /path/to/project && Rscript collect_all_keys_data.R >> logs/cron.log 2>&1
```

## ⚠️ 注意事项

1. **API KEY 安全**：`.Rprofile` 文件包含敏感信息，请勿提交到 Git 仓库
2. **请求频率**：系统会自动在查询不同 KEY 时添加1秒延迟，避免请求过快
3. **数据去重**：相同的 KEY 值只会查询一次，即使配置了多个变量名
4. **空数据**：如果某个 KEY 在指定时间范围内没有使用记录，会显示"未获取到数据"

## 🐛 故障排除

### 问题1：找不到 API KEY

确保 `.Rprofile` 文件在项目根目录，并且格式正确。

### 问题2：数据库错误

重新初始化数据库：
```bash
rm data/usage.db
Rscript -e "source('config/config.R'); source('config/database_setup.R'); init_database()"
```

### 问题3：某些 KEY 无法获取数据

- 检查 KEY 是否有效
- 确认该 KEY 在查询的时间范围内是否有使用记录
- 查看日志文件 `logs/app.log` 获取详细错误信息

## 📝 更新日志

### v2.0 (2025-10-15)
- ✨ 新增多 API KEY 支持
- ✨ 数据库结构升级，支持按 KEY 分组
- ✨ 新增便捷的数据收集脚本
- ✨ 优化数据查询和统计功能
- 🔧 使用 .Rprofile 确保环境变量正确加载

## 📞 联系方式

如有问题或建议，欢迎提交 Issue 或 Pull Request。
