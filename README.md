# DRG 医保数据采集器

医保信息自动化采集工具，基于 OpenAI Codex 自动采集国家医保局、广西医保局等权威来源的医保政策、DRG/DIP分组方案、药品编码等信息。

## 功能

- 每日自动采集医保政策动态
- DRG/DIP 分组方案信息跟踪
- 医保药品/诊疗项目/医用耗材编码更新监控
- 广西本地医保动态
- 支持每日采集和周报模式

## 使用方法

```bash
# 安装依赖
npm install

# 测试运行
./medical_insurance_collector.sh test

# 手动执行每日采集
./medical_insurance_collector.sh daily

# 手动执行周报采集
./medical_insurance_collector.sh weekly
```

## 配置

修改脚本中的 `OUTPUT_DIR` 变量可更改数据输出目录。

## 定时任务

```bash
# 每天早上 8:00 执行日常采集
0 8 * * * /newVol/work_code11/drg-data-collector/medical_insurance_collector.sh daily >> /newVol/work_code11/medical_docs/logs/cron.log 2>&1

# 每周一早上 9:00 执行周报采集
0 9 * * 1 /newVol/work_code11/drg-data-collector/medical_insurance_collector.sh weekly >> /newVol/work_code11/medical_docs/logs/cron.log 2>&1
```