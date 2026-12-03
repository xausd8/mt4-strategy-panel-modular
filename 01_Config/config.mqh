// StrategyPanel v1 配置层。职责：输入参数、对象前缀、数据目录、基准尺寸、颜色、缩放与面板全局状态。
// 修改入口：想改外观只动 BASE_ 系列宏和 CLR_ 颜色；想加页签改 TAB_COUNT 与 g_tab_name；想换数据目录改 SP_DATA_DIR。
// 依赖方向：本文件位于最底层，不 include 任何项目文件，被其余全部文件使用。
// 分层约定：01_Config 配置 → 02_GUI 界面(对象/面板/表格) → 03_Data 持久化 → 04_Trade 交易 → 05_Modules 四大业务模块。
#ifndef SP_CONFIG_MQH
#define SP_CONFIG_MQH
//--- 对象名前缀（面板控件与图表预测线分开，避免误删）--------------------------------
#define SP_OBJ_PREFIX    "sp2_"                  // 面板全部控件对象名前缀，批量删除/命中判定都靠它
#define SP_MENU_PREFIX   "sp2_menu"              // 弹出选择框对象前缀（临时，关闭即删）
#define SP_EDIT_PREFIX   "sp2_edit"              // 行内临时输入框对象前缀（回车保存后立即删除）
#define SP_FCAST_PREFIX  "sp2f_"                 // 行情预测画线对象前缀，画在 K 线时间/价格坐标系上
#define SP_REG_PREFIX    "sp2_reg"               // 注册表自检用前缀，无实际控件
//--- 本地持久化（全部相对 MQL4\Files\ 目录）--------------------------------------
#define SP_DATA_DIRNAME  "策略面板数据"            // Files 下的数据子目录名（断电重启后靠它恢复）
#define SP_DATA_DIR      "策略面板数据\\"          // 所有数据文件的路径前缀
#define SP_FILE_PLAN     "策略计划.csv"            // 策略计划列表（未开仓的策略也保存）
#define SP_FILE_EXIT     "持仓平仓策略.csv"         // 每张持仓单被指定的平仓策略
#define SP_FILE_MEMO     "订单备注.csv"            // 订单备注，持仓页与已平仓页共用
#define SP_FILE_EXPORT   "已平仓导出_"             // 已平仓订单导出 CSV 的文件名前缀
//--- 页签定义--------------------------------------------------------------------
#define TAB_MAIN         0                       // 第 0 页：主菜单（启动默认页，一级导航入口）
#define TAB_POSITION     1                       // 第 1 页：持仓订单管理
#define TAB_HISTORY      2                       // 第 2 页：已平仓订单管理
#define TAB_PLAN         3                       // 第 3 页：策略计划列表
#define TAB_PREDICT      4                       // 第 4 页：行情分析与预测
#define TAB_COUNT        5                       // 页签总数，加页改这里并补 页_名称
//--- 平仓策略类型（持仓页可逐单修改，写入 SP_FILE_EXIT）----------------------------
#define EXIT_FIXED       1                       // 固定止损止盈：按点数挂 SL/TP
#define EXIT_TRAIL       2                       // 移动止损：盈利后按跟踪点数回撤平仓
#define EXIT_BREAKEVEN   3                       // 保本止损：盈利达阈值后把 SL 推到开仓价
#define EXIT_TIME        4                       // 限时平仓：持仓超过设定分钟数直接平
#define EXIT_MANUAL      5                       // 仅手动：程序不自动平，右键快捷平仓可用
#define EXIT_COUNT       5                       // 平仓策略数量
#define EXIT_NONE        0                       // 未设置（新单默认按固定止损止盈处理）
//--- 开仓因子类型（策略计划页可选，条件触发自动开仓）---------------------------------
#define FACTOR_MA        1                       // 均线交叉：参数1=快周期 参数2=慢周期
#define FACTOR_RSI       2                       // RSI 超买超卖：参数1=周期 参数2=阈值
#define FACTOR_MACD      3                       // MACD 金叉死叉：参数1=快 参数2=慢
#define FACTOR_BANDS     4                       // 布林带突破：参数1=周期 参数2=带宽倍数
#define FACTOR_PRICE     5                       // 到价触发：参数1=多头触发价 参数2=空头触发价
#define FACTOR_COUNT     5                       // 因子数量
//--- 交易方向-------------------------------------------------------------------
#define DIR_BOTH         0                       // 多空双向都允许
#define DIR_LONG         1                       // 只做多
#define DIR_SHORT        2                       // 只做空
//--- 基准尺寸（字号 9、DPI 96 时的标准值，改一处全局生效）------------------------------
#define BASE_FONT_SIZE   9                       // 基准字号
#define BASE_PANEL_W     800                     // 基准面板宽度（按最宽页十列合计定，改小会裁列）
#define BASE_FIXED_H     114                     // 固定区基准高度：标题26+页签24+工具栏24+表头20+状态栏20
#define BASE_BARS_H      56                      // 预测页幅度分布条形图区的基准预留高度（含底部标签）
#define BASE_TITLE_H     26                      // 基准标题栏高度
#define BASE_TAB_H       24                      // 基准页签栏高度
#define BASE_TOOL_H      24                      // 基准工具栏高度（每页按钮区）
#define BASE_HEAD_H      20                      // 基准表头高度
#define BASE_ROW_H       18                      // 基准行高
#define BASE_SCROLL_W    12                      // 基准滚动条宽度
#define BASE_STATUS_H    20                      // 基准底部状态栏高度
#define BASE_INSET       3                       // 基准文字内边距
#define BASE_BTN_W       56                      // 基准按钮宽度
#define BASE_CLOSE_W     22                      // 基准标题栏按钮宽度
//--- 容量上限-------------------------------------------------------------------
#define MAX_OBJECTS      4000                     // 对象注册表容量上限
#define MAX_COLS         14                       // 表格最大列数（策略计划含因子族列后共 13 列）
#define MAX_ROWS         400                      // 表格最大数据行数
#define MAX_VIS_ROWS     40                       // 表格最大可视行数（缓冲维度，UserVisibleRows 的上限）
#define MAX_BTN          16                       // 工具栏按钮最大数量
#define MAX_MENU         10                       // 弹出选择框最大项数
#define MAX_STRAT        60                       // 策略计划最大条数
#define MAX_EXIT_MAP     400                      // 持仓平仓策略映射最大条数
#define MAX_MEMO_MAP     600                      // 订单备注映射最大条数
#define TIMER_MS         30                       // OnTimer 节流间隔（毫秒）
//--- 颜色（深色主题，与截图习惯一致）----------------------------------------------
#define CLR_TITLE        C'45,91,158'             // 标题栏背景
#define CLR_TITLE_LN     C'36,74,130'             // 标题栏边框
#define CLR_TAB_BG       C'50,50,50'              // 页签栏背景
#define CLR_TAB_ON       C'60,90,140'             // 选中页签背景
#define CLR_TAB_OFF      C'40,40,40'              // 未选中页签背景
#define CLR_TOOL_BG      C'43,43,43'              // 工具栏背景
#define CLR_BTN          C'62,62,62'              // 按钮背景
#define CLR_BTN_HOVER    C'84,84,84'              // 按钮悬停背景
#define CLR_HEAD         C'58,58,58'              // 表头背景
#define CLR_ROW_A        C'37,37,37'              // 奇数行背景
#define CLR_ROW_B        C'46,46,46'              // 偶数行背景
#define CLR_ROW_SEL      C'70,96,138'             // 选中行背景
#define CLR_GRID         C'64,64,64'              // 网格线
#define CLR_PANEL_BG     C'31,31,31'              // 面板内容区背景
#define CLR_TEXT         C'224,224,224'           // 常规文字
#define CLR_TEXT_DIM     C'150,150,150'           // 弱化文字
#define CLR_TEXT_HI      C'144,192,255'           // 高亮文字
#define CLR_WHITE        C'255,255,255'           // 白色
#define CLR_PROFIT       C'0,190,100'             // 盈利绿
#define CLR_LOSS         C'220,70,70'             // 亏损红
#define CLR_WARN         C'240,170,60'            // 提醒橙
#define CLR_MENU_BG      C'52,52,52'              // 弹出框背景
#define CLR_CLOSE        C'180,60,60'             // 关闭按钮底色
#define CLR_BG_EDIT      C'28,28,28'              // 输入框底色
//--- 用户输入参数----------------------------------------------------------------
input int    UserFontSize      = 9;               // 字号：调大后面板整体等比放大（推荐 9~18）
input int    UserVisibleRows   = 12;              // 表格显示行数：面板高度随行数自动伸缩（1~40）
input int    PanelX            = 24;              // 面板初始左上角 X 像素
input int    PanelY            = 24;              // 面板初始左上角 Y 像素
input double DefaultLots       = 0.01;            // 新建策略默认手数
input int    MagicBase         = 202600;          // 魔术号基数：策略魔术号 = 基数 + 行号
input int    SlippagePoints    = 30;              // 下单允许滑点（点）
input double DefaultSLPoints   = 300;             // 默认止损点数
input double DefaultTPPoints   = 600;             // 默认止盈点数
input double DefaultTrailPoints= 200;             // 默认移动止损跟踪点数
input int    DefaultCloseMins  = 60;              // 默认限时平仓分钟数
input bool   AllowAutoOpen     = true;            // 是否允许条件触发自动开仓
input bool   AllowAutoClose    = true;            // 是否允许平仓策略自动平仓
input bool   ShowForecast      = true;            // 是否在图上绘制行情预测
input int    ForecastBars      = 12;              // 预测向前延伸的 K 线根数
input bool   StartupClearAll   = true;            // 启动时清空图表全部对象（交付要求：运行前清屏）
//--- 运行时尺寸（OnInit 按字号与 DPI 算出，全部为实际像素）-----------------------------
int g_font_size   = 9;                            // 当前实际字号
int g_dpi         = 96;                           // 屏幕 DPI
double g_dpi_scale = 1.0;                         // DPI 缩放倍率
double g_scale    = 1.0;                          // 综合缩放倍率（字号 × DPI）
int g_panel_w     = 720;                          // 面板实际宽度
int g_panel_h     = 520;                          // 面板实际高度
int g_title_h     = 26;                           // 标题栏实际高度
int g_tab_h       = 24;                           // 页签栏实际高度
int g_tool_h      = 24;                           // 工具栏实际高度
int g_head_h      = 20;                           // 表头实际高度
int g_row_h       = 18;                           // 行高
int g_scroll_w    = 12;                           // 滚动条宽度
int g_status_h    = 20;                           // 状态栏高度
int g_inset       = 3;                            // 文字内边距
int g_btn_w       = 56;                           // 按钮宽度
int g_close_w     = 22;                           // 标题栏按钮宽度
int g_rows_want   = 12;                           // 期望显示行数（UserVisibleRows 钳制后的实际值）
int g_bars_h      = 0;                            // 预测页条形图区预留高度，其他页为 0
//--- 面板与交互状态----------------------------------------------------------------
int  g_panel_x    = 24;                           // 面板左上角绝对 X
int  g_panel_y    = 24;                           // 面板左上角绝对 Y
int  g_target_x   = 24;                           // 节流目标 X（鼠标事件只写这里）
int  g_target_y   = 24;                           // 节流目标 Y
bool g_move_pending = false;                      // 面板位移待 OnTimer 消费
int  g_tab        = TAB_MAIN;                   // 当前页签（默认停在主菜单）
bool g_minimized  = false;                        // 面板是否收起（只留标题栏）
bool g_dragging   = false;                        // 正在拖动标题栏
int  g_drag_off_x = 0;                            // 拖动抓取点相对面板 X
int  g_drag_off_y = 0;                            // 拖动抓取点相对面板 Y
bool g_mouse_down = false;                        // 左键是否按下
int  g_mouse_btn  = 0;                            // 最近一次鼠标按键位掩码
bool g_chart_scroll_orig = true;                  // 图表原始拖拽状态
int  g_cw         = 1200;                         // 图表可视宽度像素
int  g_ch         = 700;                          // 图表可视高度像素
//--- 全局业务开关（OnTimer 里按秒节流用）--------------------------------------------
datetime g_last_refresh = 0;                      // 上次表格数据刷新时刻
datetime g_last_signal  = 0;                      // 上次信号扫描时刻（按 K 线收盘）
datetime g_last_trade   = 0;                      // 上次执行平仓策略时刻
string   g_status       = "";                     // 底部状态栏提示文字
double   g_point        = 0.00001;                // 当前品种点值
int      g_digits       = 5;                      // 当前品种小数位
int      g_hist_limit   = 200;                    // 已平仓页最多显示条数
int      g_fcast_bars   = 12;                     // 预测外推根数（运行时可调，input 只读故另设）
int      g_fcast_line   = -1;                     // 已画图对应的表格行（脏判定用）
int      g_fcast_sig    = -1;                     // 柱状图数据指纹（脏判定用）
int      g_row_clicked  = -1;                     // 最近点击到的表格行号
int      g_col_clicked  = -1;                     // 最近点击到的表格列号
int      g_ticket_clicked = 0;                    // 最近点击行对应的订单号
//--- 页签名称（下标即 TAB_ 常量）-----------------------------------------------------
string g_tab_name[TAB_COUNT] = {"主菜单","持仓订单","已平仓订单","策略计划","行情预测"}; // 页签按钮文字
//--- 缩放函数：把 BASE 像素值换算成当前实际像素------------------------------------------
int S(int v)
  {
   int r = (int)(v * g_scale + 0.5);               // 四舍五入避免累计偏移
   if(r < 1) r = 1;                                // 最小 1 像素，防止除零与尺寸为 0
   return r;
  }
//--- 数值文本工具-------------------------------------------------------------------
string 价格文本(double v)
  {
   return DoubleToString(v, g_digits);              // 按当前品种小数位输出价格
  }
string 点数文本(double pts)
  {
   return DoubleToString(pts, 0);                  // 点数一律取整显示
  }
string 盈亏文本(double money)
  {
   return DoubleToString(money, 2);                // 盈亏金额两位小数
  }
string 方向文本(int type)
  {
   if(type == OP_BUY)  return "多";                 // 买单显示多
   if(type == OP_SELL) return "空";                 // 卖单显示空
   return "-";                                     // 其他类型不显示方向
  }
#endif
// 配置层结束标记，防止被重复包含时丢失宏定义。