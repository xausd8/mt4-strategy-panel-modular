// StrategyPanel v1 · 模块〇：主菜单（一级导航，启动默认页）。
// 职责：把所有功能入口列成一张表，点某行即跳入对应模块页（二级），进入模块后再点列弹出族/因子/参数（三级）。
// 三级结构：主菜单(本页) → 模块页签栏+工具栏(次菜单) → 表格内点列弹选择框(子菜单)。
// 列顺序：序号 / 功能模块 / 说明 / 实时状态。点行 panel_切页 跳入；本菜单不画任何业务控件。
// 修改入口：加模块行 = 在 装载列/刷新/单元格 三处各加一项；状态统计在此集中，勿散落到其它模块。
#ifndef SP_MOD_MAIN_MQH
#define SP_MOD_MAIN_MQH
//--- 主菜单行 → 目标页常量表（顺序即显示顺序）------------------------------------------------
int g_main_target[4];                           // 每行跳转的目标页签
string g_main_desc[4];                           // 每行说明文字
//--- 装载主菜单列定义-----------------------------------------------------------------------
void mod_主菜单_装载列()
  {
   g_main_target[0] = TAB_POSITION;                                                             // 行0 → 持仓
   g_main_target[1] = TAB_HISTORY;                                                              // 行1 → 已平仓
   g_main_target[2] = TAB_PLAN;                                                                  // 行2 → 策略计划
   g_main_target[3] = TAB_PREDICT;                                                              // 行3 → 行情预测
   g_main_desc[0] = "表格列示当前持仓，逐单改平仓策略，左键点列或工具栏平仓";                       // 持仓说明
   g_main_desc[1] = "历史定单表，备注列可编辑并落盘，一键导出 CSV";                                 // 历史说明
   g_main_desc[2] = "配置未开仓策略：因子族→族内因子→参数，条件触发自动开单";                        // 策略说明
   g_main_desc[3] = "对每条策略用回归+ATR 外推未来走向，图上画预测线";                              // 预测说明
   string nm[4];
   int    wd[4];
   int    al[4];
   nm[0]="进入"; wd[0]=44;  al[0]=ALIGN_CENTER;                                                  // 行号/进入提示
   nm[1]="功能模块"; wd[1]=110; al[1]=ALIGN_LEFT;                                               // 模块名
   nm[2]="说明";   wd[2]=300; al[2]=ALIGN_LEFT;                                                  // 功能说明
   nm[3]="实时状态"; wd[3]=120; al[3]=ALIGN_CENTER;                                              // 统计数据
   table_设列(4, nm, wd, al);
  }
//--- 统计各模块实时状态文字（轻量，主菜单停留时每秒刷新）--------------------------------------
string 主菜单状态(int row)
  {
   if(row == 0)
     {
      int n = 0;
      for(int i = 0; i < OrdersTotal(); i++)                                                     // 本品种持仓数
        {
         if(!OrderSelect(i, SELECT_BY_POS, MODE_TRADES)) continue;
         if(OrderSymbol() != Symbol() || OrderType() > OP_SELL) continue;
         n++;
        }
      return StringFormat("持仓 %d 单", n);
     }
   if(row == 1)
     {
      int total = 0;
      for(int k = OrdersHistoryTotal() - 1; k >= 0 && total < g_hist_limit; k--)                  // 本品种已平数(到上限)
        {
         if(!OrderSelect(k, SELECT_BY_POS, MODE_HISTORY)) continue;
         if(OrderType() > OP_SELL || OrderCloseTime() == 0) continue;
         if(OrderSymbol() != Symbol()) continue;
         total++;
        }
      return StringFormat("已平 %d 单", total);
     }
   if(row == 2)
     {
      int on = 0;
      for(int j = 0; j < g_strat_cnt; j++) if(g_strat[j].enable) on++;                            // 启用策略数
      return StringFormat("策略 %d / 启 %d", g_strat_cnt, on);
     }
   return StringFormat("可预测 %d 条", g_strat_cnt);                                             // 预测行：按策略数
  }
//--- 填充可视行缓冲-------------------------------------------------------------------------
void mod_主菜单_刷新()
  {
   g_rows_total = 4;                                                                             // 固定四行模块入口
   for(int r = 0; r < g_vis_rows; r++)
     {
      if(r >= g_rows_total)
        {
         for(int c = 0; c < g_cols; c++) table_填缓冲("", CLR_TEXT, r, c);
         continue;
        }
      table_填缓冲(IntegerToString(r + 1),        CLR_TEXT_DIM, r, 0);                          // 序号
      table_填缓冲(g_tab_name[g_main_target[r]],  CLR_WHITE,    r, 1);                          // 模块名
      table_填缓冲(g_main_desc[r],                CLR_TEXT,     r, 2);                          // 说明
      table_填缓冲(主菜单状态(r),                  CLR_TEXT_HI,  r, 3);                          // 实时状态
     }
   table_刷新();
   提示("主菜单：点任意一行进入对应模块（次菜单=页签栏，子菜单=进入后点列）");
  }
//--- 主菜单工具栏按钮（仅一个返回/说明按钮位，保持与其它页一致）--------------------------------
void mod_主菜单_按钮(int idx)
  {
   if(idx == 0) { mod_主菜单_刷新(); 提示("状态已刷新"); }
   else 提示("主菜单无需该操作");
   ChartRedraw();
  }
//--- 主菜单单元格事件：点行跳入对应模块页（二级导航）---------------------------------------------
void mod_主菜单_单元格(int drow, int col, bool right)
  {
   if(right) return;                                                                             // 右键交回系统菜单
   if(drow < 0 || drow >= 4) return;
   panel_切页(g_main_target[drow]);                                                              // 跳入模块页
  }
#endif
// 主菜单模块结束标记。