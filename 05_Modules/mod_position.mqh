// StrategyPanel v1 · 模块一：持仓订单管理（对应需求 3.1）。
// 职责：表格显示当前持仓；每单可改平仓策略并落盘 CSV；右键快捷平仓；选中行即时反映浮动盈亏。
// 列顺序：单号 / 方向 / 品种 / 手数 / 开仓价 / 现价 / 盈亏 / 止损止盈 / 平仓策略 / 备注。
// 交互入口：点「平仓策略」列 → 弹出选择框写回文件；点「备注」列 → 行内输入框；表格区右键 → 快捷平仓菜单。
// 数据行下标 → 订单号：靠 g_pos_ticket[]，刷新时重建，事件回调按 drow 反查 ticket。
#ifndef SP_MOD_POS_MQH
#define SP_MOD_POS_MQH
int    g_pos_ticket[MAX_ROWS];               // 当前持仓列表：行下标 → 订单号
double g_pos_profit[MAX_ROWS];               // 当前持仓列表：行下标 → 浮动盈亏（上色用）
double g_pos_sum_money = 0;                  // 当前持仓浮动盈亏合计
//--- 采集全部持仓（含挂单方向的市价单），刷新到表格缓冲-------------------------------------------
void 持仓_采集()
  {
   int n = 0;
   double total = 0;                                                                          // 合计浮动盈亏
   for(int i = 0; i < OrdersTotal() && n < MAX_ROWS; i++)
     {
      if(!OrderSelect(i, SELECT_BY_POS, MODE_TRADES)) continue;
      if(OrderType() > OP_SELL) continue;                                                     // 只要买卖市价单
      if(OrderSymbol() != Symbol()) continue;                                                 // 只列本品种
      double pnl = OrderProfit() + OrderSwap() + OrderCommission();                           // 含库存费与手续费
      g_pos_ticket[n] = OrderTicket();
      g_pos_profit[n] = pnl;
      total = total + pnl;
      n++;
     }
   g_rows_total = n;
   g_pos_sum_money = total;                                                                   // 直接存金额，避免取整丢精度
  }
//--- 装载持仓页列定义（切页调用）-----------------------------------------------------------
void mod_持仓_装载列()
  {
   string nm[10];
   int    wd[10];
   int    al[10];
   nm[0]="单号";      wd[0]=52;  al[0]=ALIGN_CENTER;                                          // 订单号
   nm[1]="方向";      wd[1]=30;  al[1]=ALIGN_CENTER;                                           // 多/空
   nm[2]="品种";      wd[2]=62;  al[2]=ALIGN_CENTER;                                           // 品种名
   nm[3]="手数";      wd[3]=38;  al[3]=ALIGN_CENTER;                                           // 手数
   nm[4]="开仓价";    wd[4]=66;  al[4]=ALIGN_RIGHT;                                            // 开仓价
   nm[5]="现价";      wd[5]=66;  al[5]=ALIGN_RIGHT;                                            // 现价
   nm[6]="盈亏";      wd[6]=58;  al[6]=ALIGN_RIGHT;                                            // 浮动盈亏
   nm[7]="止损止盈";  wd[7]=92;  al[7]=ALIGN_CENTER;                                           // SL/TP
   nm[8]="平仓策略";  wd[8]=86;  al[8]=ALIGN_CENTER;                                           // 可点击修改
   nm[9]="备注";      wd[9]=110; al[9]=ALIGN_LEFT;                                             // 可点击编辑
   table_设列(10, nm, wd, al);
  }
//--- 填充可视行缓冲（只写文字，不建对象）---------------------------------------------------
void mod_持仓_刷新()
  {
   持仓_采集();
   for(int r = 0; r < g_vis_rows; r++)
     {
      int d = g_scroll + r;
      if(d >= g_rows_total)
        {
         for(int c = 0; c < g_cols; c++) table_填缓冲("", CLR_TEXT, r, c);                     // 空行清空
         continue;
        }
      int tk = g_pos_ticket[d];
      if(!OrderSelect(tk, SELECT_BY_TICKET)) { for(int k = 0; k < g_cols; k++) table_填缓冲("", CLR_TEXT, r, k); continue; }
      bool buy = (OrderType() == OP_BUY);
      double cur = buy ? Bid : Ask;
      double p1 = 0, p2 = 0;
      int et = 取单平仓策略(tk, p1, p2);
      string sltp = 价格文本(OrderStopLoss()) + " / " + 价格文本(OrderTakeProfit());
      double pnl = g_pos_profit[d];
      color  pc = (pnl >= 0) ? CLR_PROFIT : CLR_LOSS;                                          // 盈亏上色
      table_填缓冲(IntegerToString(tk),            CLR_TEXT,      r, 0);                        // 单号
      table_填缓冲(方向文本(OrderType()),           pc,            r, 1);                        // 方向
      table_填缓冲(OrderSymbol(),                  CLR_TEXT,      r, 2);                        // 品种
      table_填缓冲(DoubleToString(OrderLots(), 2), CLR_TEXT,      r, 3);                        // 手数
      table_填缓冲(价格文本(OrderOpenPrice()),      CLR_TEXT,      r, 4);                        // 开仓价
      table_填缓冲(价格文本(cur),                   CLR_TEXT,      r, 5);                        // 现价
      table_填缓冲(盈亏文本(pnl),                  pc,            r, 6);                        // 盈亏
      table_填缓冲(sltp,                          CLR_TEXT_DIM,  r, 7);                        // 止损止盈
      table_填缓冲(平仓策略名(et),                 CLR_TEXT_HI,   r, 8);                        // 平仓策略
      table_填缓冲(取单备注(tk),                   CLR_TEXT,      r, 9);                        // 备注
     }
   table_刷新();
   提示(StringFormat("持仓 %d 单 | 浮动盈亏合计 %s | 右键表格可快捷平仓", g_rows_total, 盈亏文本(g_pos_sum_money)));
  }
//--- 平仓策略选择框（点击第 8 列时弹出）------------------------------------------------------
void 持仓_弹平仓策略(int drow)
  {
   int tk = g_pos_ticket[drow];
   string items[EXIT_COUNT];
   int    vals[EXIT_COUNT];
   items[0]="固定止损止盈"; vals[0]=EXIT_FIXED;                                                 // 挂 SL/TP
   items[1]="移动止损";     vals[1]=EXIT_TRAIL;                                                 // 跟踪平仓
   items[2]="保本止损";     vals[2]=EXIT_BREAKEVEN;                                             // 到点推保本
   items[3]="限时平仓";     vals[3]=EXIT_TIME;                                                  // 超时平
   items[4]="仅手动";       vals[4]=EXIT_MANUAL;                                                // 不自动平
   int px = S(BASE_INSET);
   for(int c = 0; c < 8 && c < g_cols; c++) px = px + g_col_w[c];                               // 定位该列 X
   int py = g_body_top + (drow - g_scroll) * g_row_h;
   table_弹选择("exit", drow, 8, px, py, items, vals, EXIT_COUNT);
   提示(StringFormat("单号 %d：请选择平仓策略", tk));
  }
//--- 原「持仓_弹快捷平仓 / 持仓_快捷动作」已删除：MT4 图表右键弹系统菜单，面板右键不可靠。
//--- 平仓/批量平仓/改止损止盈/脱管 全部改由工具栏按钮与左键点「平仓策略 / 止损止盈」列承接。
//--- 快速改止损止盈：提供几档常用点数--------------------------------------------------------
void 持仓_弹止损选项(int tk)
  {
   string items[5];
   int    vals[5];
   items[0]="止损 100 / 止盈 200";  vals[0]=1;
   items[1]="止损 200 / 止盈 400";  vals[1]=2;
   items[2]="止损 300 / 止盈 600";  vals[2]=3;
   items[3]="止损 500 / 止盈 1000"; vals[3]=4;
   items[4]="清除止损止盈";         vals[4]=5;
   int px = S(BASE_INSET);
   for(int c = 0; c < 7 && c < g_cols; c++) px = px + g_col_w[c];
   int py = g_body_top + S(BASE_ROW_H);
   table_弹选择("sltp", tk, -1, px, py, items, vals, 5);
   提示(StringFormat("单号 %d：选择止损止盈档位", tk));
  }
//--- 应用止损止盈档位------------------------------------------------------------------------
void 持仓_设止损档位(int tk, int level)
  {
   if(!OrderSelect(tk, SELECT_BY_TICKET)) return;
   double pts_sl = 100, pts_tp = 200;
   if(level == 2) { pts_sl = 200; pts_tp = 400; }
   if(level == 3) { pts_sl = 300; pts_tp = 600; }
   if(level == 4) { pts_sl = 500; pts_tp = 1000; }
   bool buy = (OrderType() == OP_BUY);
   double op = OrderOpenPrice();
   if(level == 5)
     {
      交易_改止损止盈(tk, 0, 0);
      设单平仓策略(tk, EXIT_MANUAL, 0, 0);                                                      // 手动模式不再补挂
      提示(StringFormat("单号 %d 已清除止损止盈", tk));
      return;
     }
   double sl = 交易_加点(op, pts_sl, !buy);
   double tp = 交易_加点(op, pts_tp, buy);
   交易_改止损止盈(tk, sl, tp);
   设单平仓策略(tk, EXIT_FIXED, pts_sl, pts_tp);                                                // 同步落盘
   提示(StringFormat("单号 %d 止损止盈已设为 %d/%d 点", tk, pts_sl, pts_tp));
  }
//--- 平仓策略被选择（drow 为数据行）----------------------------------------------------------
void 持仓_应用平仓策略(int drow, int etype)
  {
   if(drow < 0 || drow >= g_rows_total) return;
   int tk = g_pos_ticket[drow];
   double p1 = DefaultSLPoints, p2 = DefaultTPPoints;
   if(etype == EXIT_TRAIL)     { p1 = DefaultTrailPoints; p2 = 0; }
   if(etype == EXIT_BREAKEVEN) { p1 = 80;                 p2 = 30; }
   if(etype == EXIT_TIME)      { p1 = DefaultCloseMins;   p2 = 0; }
   if(etype == EXIT_MANUAL)    { p1 = 0;                  p2 = 0; }
   设单平仓策略(tk, etype, p1, p2);                                                             // 写文件，断电重启仍生效
   提示(StringFormat("单号 %d 平仓策略已改为：%s（已保存到本地文件）", tk, 平仓策略名(etype)));
   mod_持仓_刷新();
  }
//--- 持仓页工具栏按钮（顺序：0刷新 1开多 2开空 3平选中 4一键全平 5脱管选中 6保存）---------------
void mod_持仓_按钮(int idx)
  {
   if(idx == 0) { mod_持仓_刷新(); 提示("持仓已刷新"); }
   else if(idx == 1) { 交易_手动开仓(OP_BUY, DefaultLots); }
   else if(idx == 2) { 交易_手动开仓(OP_SELL, DefaultLots); }
   else if(idx == 3 && g_sel_row >= 0 && g_sel_row < g_rows_total)
      交易_平仓(g_pos_ticket[g_sel_row], "面板按钮平仓选中单");
   else if(idx == 4)
     {
      int n = 0;
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         if(!OrderSelect(i, SELECT_BY_POS, MODE_TRADES)) continue;
         if(OrderSymbol() != Symbol() || OrderType() > OP_SELL) continue;
         if(交易_平仓(OrderTicket(), "一键全平")) n++;
        }
      提示(StringFormat("一键平仓完成，共 %d 单", n));
      mod_持仓_刷新();
     }
   else if(idx == 5 && g_sel_row >= 0 && g_sel_row < g_rows_total)
     {
      删单平仓策略(g_pos_ticket[g_sel_row]);                                                      // 该单脱离自动平仓管理（原右键功能）
      提示(StringFormat("单号 %d 已脱离自动平仓管理", g_pos_ticket[g_sel_row]));
      mod_持仓_刷新();
     }
   else if(idx == 6) { 数据_写全部(); 提示("全部数据已保存到 Files\\策略面板数据\\"); }
   else 提示("请先选中行，或该按钮无操作");
   ChartRedraw();
  }
//--- 持仓页单元格点击事件（只响应左键点列；右键交给 MT4 系统，面板不处理）----------------------
void mod_持仓_单元格(int drow, int col, bool right)
  {
   if(right) return;                                                                            // 右键不接管，避免与 MT4 系统菜单冲突
   if(drow < 0 || drow >= g_rows_total) return;
   int tk = g_pos_ticket[drow];
   if(col == 8)      { 持仓_弹平仓策略(drow); return; }                                         // 改平仓策略
   if(col == 7)      { 持仓_弹止损选项(tk);   return; }                                         // 改止损止盈档位
   if(col == 9)                                                                                    // 备注行内编辑
     {
      table_行内编辑("memo", drow, 9, 取单备注(tk));
      提示("输入备注后按回车保存");
     }
  }
#endif
// 持仓模块结束标记。