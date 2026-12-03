//+------------------------------------------------------------------+
//|                                                  策略面板_v1.mq4 |
//|  MT4 可视化策略面板 v1 - 完整功能版（完全自包含，零外部 include） |
//| 分层结构（依赖方向自上而下，改哪层只碰哪个目录）：                |
//|   01_Config   输入参数、BASE 基准尺寸、颜色、缩放、全局状态        |
//|   02_GUI      objects 对象与注册表 / panel 标题页签工具栏 / table 表格 |
//|   03_Data     data 结构体 + CSV 读写 + 断电重启恢复                |
//|   04_Trade    trade 下单平仓 + 平仓策略引擎 + 因子信号             |
//|   05_Modules  四大业务模块：持仓 / 已平仓 / 策略计划 / 行情预测    |
//|   06_Event    oce   事件分发（按钮、单元格、弹框、行内编辑）        |
//| 事件链路：OnChartEvent → OCE_主 → panel/table 命中 → 单元格事件/选择事件/编辑完成 |
//| 性能要点：对象注册表 + 鼠标事件只写状态 + OnTimer 30ms 节流消费 + 滚动只更新可视行 |
#property strict
#property version   "1.00"
#property description "MT4 可视化策略面板 v1（持仓/历史/策略计划/行情预测，策略与备注本地持久化）"
#include "01_Config\config.mqh"                                                                  // 配置与基准尺寸
#include "04_Trade\factors.mqh"                                                                  // 量化因子库（族/因子/信号引擎；被数据层迁移与交易层共用，须先于 data 纳入）
#include "02_GUI\objects.mqh"                                                                    // 对象封装与注册表
#include "02_GUI\panel.mqh"                                                                      // 标题栏、页签、工具栏、状态栏
#include "02_GUI\table.mqh"                                                                      // 通用表格、弹框、行内编辑
#include "03_Data\data.mqh"                                                                      // 结构体与 CSV 读写
#include "04_Trade\trade.mqh"                                                                    // 交易与平仓策略引擎
#include "05_Modules\mod_main.mqh"                                                               // 模块〇 主菜单（一级导航）
#include "05_Modules\mod_position.mqh"                                                            // 模块一 持仓订单管理
#include "05_Modules\mod_history.mqh"                                                             // 模块二 已平仓订单管理
#include "05_Modules\mod_plan.mqh"                                                                // 模块三 策略计划列表
#include "05_Modules\mod_predict.mqh"                                                             // 模块四 行情分析与预测
#include "06_Event\oce.mqh"                                                                      // 事件分发
//| 首次运行没有任何策略文件时，写入三条示例策略，保证面板一开就有内容  |
void 初始化示例策略()
  {
   if(g_strat_cnt > 0) return;                                                                    // 已有数据不覆盖
   for(int i = 0; i < 3; i++)
     {
      g_strat[i].name       = StringFormat("示例策略%d", i + 1);
      g_strat[i].fam        = FAM_TREND;
      g_strat[i].factor     = T_MA_CROSS;
      g_strat[i].p1         = 5 + i * 5;
      g_strat[i].p2         = 20 + i * 10;
      g_strat[i].tf         = PERIOD_M15;
      g_strat[i].dir        = DIR_BOTH;
      g_strat[i].lots       = DefaultLots;
      g_strat[i].magic      = MagicBase + i;
      g_strat[i].enable     = false;                                                              // 示例默认停用，避免误下单
      g_strat[i].exit_type  = (i == 0) ? EXIT_FIXED : ((i == 1) ? EXIT_TRAIL : EXIT_TIME);
      g_strat[i].sl_pts     = DefaultSLPoints;
      g_strat[i].tp_pts     = DefaultTPPoints;
      g_strat[i].trail_pts  = DefaultTrailPoints;
      g_strat[i].close_mins = DefaultCloseMins;
      g_strat[i].reason     = "示例：均线交叉顺势开仓，参数请按自己的品种调整";
      g_strat[i].last_open  = 0;
     }
   g_strat_cnt = 3;
   写策略文件();
  }
//| 计算布局() 已移入 02_GUI\panel.mqh，与 panel_高度重算() 放在一起    |
int OnInit()
  {
//--- 探测 DPI 与字号，算综合缩放
   g_dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI);                                        // 屏幕 DPI
   if(g_dpi <= 0) g_dpi = 96;                                                                    // 异常值兜底
   g_dpi_scale = (double)g_dpi / 96.0;                                                            // DPI 倍率
   g_font_size = UserFontSize;
   if(g_font_size < 5)  g_font_size = 5;
   if(g_font_size > 36) g_font_size = 36;
   g_scale = ((double)g_font_size / BASE_FONT_SIZE) * g_dpi_scale;                                 // 综合倍率
   if(g_scale < 0.4) g_scale = 0.4;
   if(g_scale > 4.0) g_scale = 4.0;
//--- 全部基准尺寸换算成实际像素
   g_panel_w  = S(BASE_PANEL_W);
   g_rows_want = UserVisibleRows;                                                                    // 期望表格行数
   if(g_rows_want < 1)  g_rows_want = 1;
   if(g_rows_want > MAX_VIS_ROWS) g_rows_want = MAX_VIS_ROWS;
   g_title_h  = S(BASE_TITLE_H);
   g_tab_h    = S(BASE_TAB_H);
   g_tool_h   = S(BASE_TOOL_H);
   g_head_h   = S(BASE_HEAD_H);
   g_row_h    = S(BASE_ROW_H);
   g_scroll_w = S(BASE_SCROLL_W);
   g_status_h = S(BASE_STATUS_H);
   g_inset    = S(BASE_INSET);
   g_btn_w    = S(BASE_BTN_W);
   g_close_w  = S(BASE_CLOSE_W);
   g_panel_x  = PanelX;
   g_panel_y  = PanelY;
   g_target_x = g_panel_x;
   g_target_y = g_panel_y;
   g_fcast_bars = ForecastBars;
   g_show_lines = ShowForecast ? 1 : 0;
//--- 品种基础参数
   g_point  = SymbolInfoDouble(Symbol(), SYMBOL_POINT);                                           // 点值
   g_digits = Digits;                                                                              // 当前品种小数位
   if(g_point <= 0) g_point = 0.00001;
   g_chart_scroll_orig = (bool)ChartGetInteger(0, CHART_MOUSE_SCROLL);                            // 记住原状态
   g_cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   g_ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
//--- 行数与总高度统一收口（内部含屏幕高度兜底、条形图区按当前页预留）
   panel_高度重算();
//--- 交付要求：运行前先清空整个屏幕所有对象
   if(StartupClearAll) ObjectsDeleteAll(0);
   g_obj_count = 0;
//--- 读本地文件恢复现场（断电重启继续跑平仓策略）
   数据_读全部();
   初始化示例策略();
//--- 画界面
   计算布局();
   panel_画底板();
   OCE_建按钮表();
   panel_刷新框架();
   table_换页(g_tab);
//--- 开启事件
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);                                               // 必须手动开启，否则面板拖不动
   EventSetMillisecondTimer(TIMER_MS);
   ChartRedraw();
   return(INIT_SUCCEEDED);
  }
void OnDeinit(const int reason)
  {
   数据_写全部();                                                                                  // 任何退出都落盘，不丢策略与备注
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, false);
   ChartSetInteger(0, CHART_MOUSE_SCROLL, g_chart_scroll_orig);
   EventKillTimer();
   for(int i = 0; i < g_obj_count; i++)
      ObjectDelete(0, g_obj_names[i]);                                                             // 按注册表精确删除，不误伤用户对象
   删前缀(SP_MENU_PREFIX);
   删前缀(SP_EDIT_PREFIX);
   删前缀(SP_FCAST_PREFIX);
   g_obj_count = 0;
   Comment("");
  }
void OnTick()
  {
   交易_执行平仓();                                                                                 // 每张单按自己的平仓策略走
   datetime bt = iTime(Symbol(), Period(), 0);
   if(bt != g_last_signal)                                                                          // 每根 K 线只扫一次信号
     {
      g_last_signal = bt;
      交易_扫描信号();
     }
  }
void OnTimer()
  {
   OCE_定时器();                                                                                    // 30ms 消费位移与滚动
   if(TimeCurrent() - g_last_refresh < 1) return;                                                   // 数据刷新按秒节流
   g_last_refresh = TimeCurrent();
   if(g_minimized || g_panel_closed) return;
   mod_当前页刷新();                                                                                 // 预测页的画线与柱状图内部自带脏判定
  }
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   OCE_主(id, lparam, dparam, sparam);
  }