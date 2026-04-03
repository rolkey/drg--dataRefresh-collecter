#!/bin/bash
# 医保信息采集脚本
# 用法: ./medical_insurance_collector.sh [mode] [days]
# mode: daily (默认) | weekly | test
# days: 回溯天数，默认1（仅采集最近days天的信息）
#       初期使用时可设置较大值如30、90进行历史数据采集

MODE=${1:-daily}
DAYS=${2:-1}
OUTPUT_DIR="${OUTPUT_DIR:-/newVol/work_code11/medical_docs}"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
LOG_FILE="${OUTPUT_DIR}/logs/collector_${TIMESTAMP}.log"

# 计算回溯日期
DAYS_BACK=$((DAYS - 1))
SINCE_DATE=$(date -d "${DAYS_BACK} days ago" +%Y%m%d 2>/dev/null || date -v-${DAYS_BACK}d +%Y%m%d)

# 创建输出目录
mkdir -p "${OUTPUT_DIR}/logs"
mkdir -p "${OUTPUT_DIR}/sources"

# 核心网站配置
declare -A CORE_SOURCES=(
    ["国家医保局"]="http://www.nhsa.gov.cn/col/col14/index.html"
    ["国务院政策"]="https://www.gov.cn/zhengce/search.htm?q=%E5%8C%BB%E7%96%97%E4%BF%9D%E9%9A%9C"
    ["新华网健康"]="http://www.xinhuanet.com/health/"
)

# 补充网站配置
declare -A EXTRA_SOURCES=(
    ["人民网健康"]="http://health.people.com.cn/"
    ["国家卫健委"]="http://www.nhc.gov.cn/"
    ["广西医保局"]="http://ybj.gxzf.gov.cn/"
    ["国家医保编码数据库"]="https://code.nhsa.gov.cn/"
)

# 搜索关键词配置
KEYWORDS="医保|医疗保险|基本医保|职工医保|居民医保|医保目录|DRG|DIP|按病种付费|医保支付|医保编码|药品代码|诊疗项目|耗材编码|code.nhsa.gov.cn|分组方案|医保动态|医保新闻|医保视窗|新闻发布|活动实录"

# 日志函数
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# 更新网站列表
update_sources() {
    log "更新网站列表..."
    # 定期检查新的权威医保信息来源
    cat > "${OUTPUT_DIR}/sources/sources.json" << 'EOF'
{
    "last_updated": "",
    "core_sources": [
        {
            "name": "国家医疗保障局",
            "url": "http://www.nhsa.gov.cn/col/col14/index.html",
            "priority": 1,
            "description": "官方政策、统计数据、动态"
        },
        {
            "name": "国家医疗保障局 - 医保动态",
            "url": "http://www.nhsa.gov.cn/col/col14/index.html",
            "priority": 1,
            "description": "医保新闻动态、活动实录、政策解读"
        },
        {
            "name": "国家医疗保障局 - 医保视窗",
            "url": "http://www.nhsa.gov.cn/col/col15/index.html",
            "priority": 1,
            "description": "医保视窗新闻报道"
        },
        {
            "name": "国务院政策文件库",
            "url": "https://www.gov.cn/zhengce/search.htm?q=%E5%8C%BB%E7%96%97%E4%BF%9D%E9%9A%9C",
            "priority": 1,
            "description": "国务院层面医保政策"
        },
        {
            "name": "广西壮族自治区医保局",
            "url": "http://ybj.gxzf.gov.cn/",
            "priority": 1,
            "description": "广西本地医保政策、地方动态"
        },
        {
            "name": "国家医保信息业务编码标准数据库",
            "url": "https://code.nhsa.gov.cn/",
            "priority": 1,
            "description": "医保药品、诊疗项目、医用耗材编码数据库"
        },
        {
            "name": "新华网健康",
            "url": "http://www.xinhuanet.com/health/",
            "priority": 2,
            "description": "主流媒体报道"
        },
        {
            "name": "国家卫健委",
            "url": "http://www.nhc.gov.cn/",
            "priority": 2,
            "description": "卫生健康政策关联"
        }
    ],
    "filter_keywords": [
        "医保目录", "支付标准", "DRG", "DIP", "按病种付费",
        "参保", "报销", "药品价格", "定点医疗机构", "经办管理",
        "药品编码", "诊疗项目编码", "耗材编码", "诊断编码", "手术操作编码",
        "code.nhsa.gov.cn", "医保信息业务编码"
    ],
    "exclude_keywords": [
        "会议", "讲话", "人事", "领导", "参观", "视察"
    ]
}
EOF
    log "网站列表已更新"
}

# 生成 OpenAI Codex 任务提示
generate_prompt() {
    local mode=$1
    local output_file=$2
    
    case $mode in
        daily)
            cat << 'PROMPT'
请搜索并整理最近24小时内的中国医疗保障重要信息：

1. 信息来源：
   - 国家医疗保障局 (nhsa.gov.cn) - 重点关注"医保动态"、"新闻发布"、"政策解读"栏目
   - 国务院政策文件库
   - 新华网/人民网健康频道
   - 广西壮族自治区医保局 (ybj.gxzf.gov.cn) - 重点关注地方政策
   - 国家医保信息业务编码标准数据库 (code.nhsa.gov.cn) - 关注编码字典更新

2. 关注内容（关键词）：
   - 医保政策、医保目录调整
   - DRG/DIP分组方案、支付方式改革进展
   - 医保基金运行情况
   - 跨省就医直接结算
   - 药品/耗材集采结果
   - 长期护理保险试点
   - 医保信息编码更新（药品/诊疗项目/医用耗材/诊断手术编码）
   - 国家医保编码数据库(code.nhsa.gov.cn)更新公告
   - 医保新闻发布、活动实录、政策解读（重要！）

3. 过滤内容（不采集）：
   - 纯会议报道（无实质性政策内容）
   - 人事任免、领导视察活动（无实质信息）
   - 纯粹的统计数据（无解读）

4. 输出要求：
   - 按政策类、改革类、编码更新类、民生类分类
   - 每条信息包含：标题、来源、日期、摘要
   - 整理成结构化 Markdown 文档
   - 如有编码数据库更新，请单独列出更新内容
   - 如有重大政策变化或新闻发布，重点标注

5. 文档保存路径：请直接保存为 /newVol/work_code11/medical_docs/daily_report_{日期}.md
PROMPT
            ;;
        weekly)
            cat << 'PROMPT'
请搜索并整理本周（最近7天）的中国医疗保障重要信息汇总：

1. 信息来源：同上
2. 关注内容：同上（特别是医保编码数据库更新）
3. 输出要求：
   - 本周要闻回顾
   - 政策变化汇总
   - 编码更新汇总（如有）
   - 趋势分析
   - 整理成周报 Markdown 文档
   - 保存路径：/newVol/work_code11/medical_docs/weekly_report_{日期}.md
PROMPT
            ;;
        *)
            echo "未知模式: $mode"
            return 1
            ;;
    esac
}

# 执行采集
run_collection() {
    local mode=$1
    local prompt_file="${OUTPUT_DIR}/prompt_${mode}_${TIMESTAMP}.txt"
    local output_prefix=""
    
    case $mode in
        daily) output_prefix="daily_report" ;;
        weekly) output_prefix="weekly_report" ;;
        test) output_prefix="test_report" ;;
    esac
    
    log "开始 ${mode} 模式采集..."
    
    # 生成提示文件
    generate_prompt "$mode" "$prompt_file"
    
    # 构建完整任务
    local task=$(cat << 'TASK'
请执行以下医保信息采集任务：
TASK
    )
    
    # 根据模式确定日期格式
    local date_str=$(date +%Y%m%d)
    if [ "$mode" = "weekly" ]; then
        date_str="${date_str}_week$(date +%V)"
    fi
    
    # 使用 opencode run 执行
    log "调用 opencode 执行信息采集..."
    
    # 构建时间范围说明
    if [ "$DAYS" -eq 1 ]; then
        TIME_RANGE="最近24小时"
    else
        TIME_RANGE="最近${DAYS}天（回溯至 ${SINCE_DATE}）"
    fi

    if opencode run "请搜索并整理${TIME_RANGE}内的中国医疗保障重要信息（包括政策文件 AND 新闻动态），并分别保存到以下文件：

1. 【政策/改革/民生类】保存到: /newVol/work_code11/medical_docs/policy/${date_str}_policy_news.md
    - 医保政策、DRG/DIP分组方案、医保支付方式改革
    - 药品集采、耗材集采结果
    - 长期护理保险、跨省结算
    - 医保新闻发布、活动实录、政策解读（重要！）

2. 【医保药品编码更新】保存到: /newVol/work_code11/medical_docs/drugs/${date_str}_drugs_update.md
    - 来源: code.nhsa.gov.cn 药品分类与代码数据库更新
    - 内容: 新增药品、调入/调出药品、医保支付范围变化

3. 【诊疗项目编码更新】保存到: /newVol/work_code11/medical_docs/services/${date_str}_service_update.md
    - 来源: code.nhsa.gov.cn 医疗服务项目分类与代码数据库更新
    - 内容: 新增诊疗项目、手术操作编码调整

4. 【医用耗材编码更新】保存到: /newVol/work_code11/medical_docs/materials/${date_str}_materials_update.md
    - 来源: code.nhsa.gov.cn 医用耗材分类与代码数据库更新
    - 内容: 新增耗材、调价、编码变更

5. 【广西本地动态】保存到: /newVol/work_code11/medical_docs/guangxi/${date_str}_guangxi_news.md
    - 来源: ybj.gxzf.gov.cn
    - 广西医保政策、地方特色

重要提醒：
- 除了政策文件，也要采集新闻动态（如医保动态栏目中的重要新闻、活动实录等）
- 不要过滤掉有实质内容的新闻报道
- 过滤：纯人事任免、无实质内容的会议报道

所有文档使用 Markdown 格式，包含标题、来源、日期、摘要。" 2>&1 | tee -a "$LOG_FILE"; then
        log "采集任务完成"
    else
        log "采集任务执行中..."
    fi
}

# 清理旧文件
cleanup_old_files() {
    log "清理超过30天的旧文件..."
    find "${OUTPUT_DIR}" -name "*.md" -mtime +30 -delete
    find "${OUTPUT_DIR}/logs" -name "*.log" -mtime +30 -delete
    log "清理完成"
}

# 主流程
main() {
    log "========== 医保信息采集开始 =========="
    log "模式: $MODE, 回溯: ${DAYS}天"
    
    # 更新网站列表
    update_sources
    
    # 执行采集
    run_collection "$MODE"
    
    # 清理旧文件（仅在 daily 模式时）
    if [ "$MODE" = "daily" ]; then
        cleanup_old_files
    fi
    
    log "========== 采集完成 =========="
}

main
