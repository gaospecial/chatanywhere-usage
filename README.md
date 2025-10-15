# ChatAnywhere API 用量监控系统

基于R语言的ChatAnywhere API使用量监控和可视化Dashboard项目。

## 项目概述

本项目旨在创建一个完整的API使用量监控系统，具备以下核心功能：

1. **数据存储**: 使用SQLite数据库保存API使用记录
2. **自动更新**: 每周自动查询API使用情况并更新数据库
3. **可视化Dashboard**: 使用R Shiny创建交互式仪表板
4. **数据分析**: 提供使用趋势、成本分析等功能

## 技术架构

### 数据流程
```
ChatAnywhere API → 数据收集器 → SQLite数据库 → Shiny Dashboard
```

### 核心组件
- **配置管理** (`config/`): 系统配置和数据库初始化
- **数据层** (`src/`): 数据收集、存储和管理
- **展示层** (`dashboard/`): 用户界面和数据可视化
- **自动化** (`scheduler`): 定时任务和自动更新

## 项目结构

```
chatanywhere-usage/
├── README.md                 # 项目说明文档
├── install.R                 # 安装脚本
├── run.R                     # 运行脚本
├── config/
│   ├── config.R             # 系统配置
│   └── database_setup.R     # 数据库初始化
├── src/
│   ├── data_collector.R     # 数据收集模块
│   ├── database_manager.R   # 数据库管理
│   └── scheduler.R          # 定时任务管理
├── dashboard/
│   ├── app.R               # Shiny应用入口
│   ├── ui.R                # 用户界面定义
│   ├── server.R            # 服务器逻辑
│   └── utils.R             # 工具函数
├── data/                    # 数据目录
│   └── usage.db            # SQLite数据库
├── logs/                    # 日志目录
└── backups/                 # 备份目录
```

## 快速开始

### 1. 环境要求
- R >= 4.0.0
- 有效的ChatAnywhere API KEY

### 2. 安装和配置

#### 步骤1: 克隆项目
```bash
git clone <repository-url>
cd chatanywhere-usage
```

#### 步骤2: 设置API密钥
在系统环境变量中设置：
```bash
export CHATANYWHERE_API_KEY="your_api_key_here"
```

或在R中设置：
```r
Sys.setenv(CHATANYWHERE_API_KEY = "your_api_key_here")
```

#### 步骤3: 安装依赖
```r
source("install.R")
```

#### 步骤4: 启动Dashboard
```r
source("run.R")
```

Dashboard将在浏览器中自动打开，默认地址：http://127.0.0.1:3838

## 功能特性

### Dashboard页面

#### 1. 概览页面
- **关键指标**: 总请求数、总Token数、总费用、平均费用
- **使用趋势**: 每日Token使用量和费用双轴图表
- **模型分布**: 不同模型使用量饼图
- **最近记录**: 最新的API使用记录表格

#### 2. 详细分析页面
- **多维分析**: 成本分析、使用模式、模型对比、预测分析
- **时间粒度**: 按小时、天、周、月聚合
- **使用热力图**: 显示不同时间段的使用模式
- **预测功能**: 基于历史数据预测未来使用趋势

#### 3. 数据管理页面
- **数据库状态**: 记录总数、最后更新时间、数据库大小
- **数据导出**: 支持CSV和JSON格式导出
- **数据清理**: 清理指定天数前的旧数据
- **更新日志**: 查看历史更新记录

#### 4. 系统设置页面
- **调度器管理**: 启动/停止自动更新任务
- **API测试**: 测试API连接状态
- **数据库操作**: 备份和重新初始化数据库

### 自动化功能

#### 定时更新
- 默认每周自动更新一次
- 可自定义更新间隔（1-30天）
- 可设置查询时间范围（1-720小时）

#### 错误处理
- 自动重试机制
- 详细的错误日志记录
- 失败通知和状态监控

## 数据结构

### API数据字段
基于ChatAnywhere API接口，包含以下主要字段：
- `timestamp`: 使用时间戳
- `model`: 使用的模型名称  
- `tokens`: 消耗的Token数量
- `cost`: 产生的费用
- `request_id`: 请求唯一标识

### 数据库表结构

#### usage_records表
```sql
CREATE TABLE usage_records (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    timestamp DATETIME NOT NULL,
    model TEXT NOT NULL,
    tokens INTEGER NOT NULL,
    cost REAL NOT NULL,
    request_id TEXT UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);
```

#### update_logs表
```sql
CREATE TABLE update_logs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    update_time DATETIME NOT NULL,
    records_added INTEGER DEFAULT 0,
    records_updated INTEGER DEFAULT 0,
    status TEXT NOT NULL,
    error_message TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);
```

## 高级功能

### 数据分析
- **趋势分析**: 识别使用量变化趋势
- **成本优化**: 分析不同模型的成本效益
- **使用模式**: 发现高峰使用时段
- **预测建模**: 基于历史数据预测未来使用量

### 可视化图表
- **交互式图表**: 使用plotly创建动态图表
- **多维度展示**: 支持时间、模型、成本等多个维度
- **实时更新**: 数据变化时图表自动更新
- **导出功能**: 支持图表和数据导出

### 系统监控
- **健康检查**: 监控系统运行状态
- **性能指标**: 跟踪响应时间和成功率
- **资源使用**: 监控数据库大小和系统资源
- **告警机制**: 异常情况自动通知

## 配置选项

### 系统配置 (config/config.R)
```r
# API配置
API_CONFIG <- list(
  base_url = "https://api.chatanywhere.tech/v1/query/usage_details",
  timeout = 30,
  retry_times = 3
)

# 数据库配置
DB_CONFIG <- list(
  db_path = "data/usage.db",
  backup_path = "backups/"
)

# 调度器配置
SCHEDULER_CONFIG <- list(
  default_interval_days = 7,
  default_query_hours = 168
)
```

### 环境变量
- `CHATANYWHERE_API_KEY`: ChatAnywhere API密钥（必需）
- `DB_PATH`: 数据库文件路径（可选）
- `LOG_LEVEL`: 日志级别（可选）

## 故障排除

### 常见问题

#### 1. API连接失败
- 检查API密钥是否正确设置
- 确认网络连接正常
- 验证API接口可访问性

#### 2. 数据库错误
- 检查数据库文件权限
- 确认磁盘空间充足
- 尝试重新初始化数据库

#### 3. Dashboard无法启动
- 检查端口3838是否被占用
- 确认所有依赖包已安装
- 查看错误日志获取详细信息

#### 4. 自动更新失败
- 检查调度器状态
- 查看更新日志
- 验证API密钥有效性

### 日志文件
- 应用日志: `logs/app.log`
- 更新日志: 数据库中的`update_logs`表
- 系统日志: R控制台输出

## 开发和扩展

### 添加新功能
1. 在相应模块中添加函数
2. 更新Dashboard界面
3. 测试功能完整性
4. 更新文档

### 自定义配置
- 修改`config/config.R`中的配置项
- 添加新的环境变量
- 扩展数据库表结构

### 性能优化
- 优化数据库查询
- 实现数据缓存机制
- 异步处理长时间任务

## 部署建议

### 生产环境
- 使用专用服务器或云服务
- 配置反向代理（如nginx）
- 设置SSL证书
- 实现负载均衡

### 安全考虑
- 保护API密钥安全
- 限制网络访问
- 定期备份数据
- 监控异常访问

## 许可证

MIT License - 详见LICENSE文件

## 贡献指南

欢迎提交Issue和Pull Request来改进项目。

## 联系方式

如有问题或建议，请通过以下方式联系：
- 提交GitHub Issue
- 发送邮件至项目维护者

---

**注意**: 请确保在使用前正确设置API密钥，并定期备份重要数据。
