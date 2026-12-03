// StrategyPanel v1 · 模块二：已平仓订单管理（对应需求 3.2）。
// 职责：历史定单表格；备注列点击直接编辑并以 CSV 落盘；支持导出完整历史为 CSV 文件。
// 列顺序：单号 / 方向 / 品种 / 手数 / 开仓价 / 平仓价 / 平仓时间 / 盈亏 / 备注。
// 备注链路：点击第 8 列 → table_行内编辑() → CHARTEVENT_OBJECT_ENDEDIT → 编辑完成() → 设单备注() → 写文件。
// 导出：工具栏「导出CSV」按当前显示条数写出 已平仓导出_品种_日期.CSV，UTF-8 加 BOM 便于 Excel 打开中文。
#ifndef SP_MOD_HIST_MQH
#define SP_MOD_HIST_MQH
int    g_his_ticket[MAX_ROWS];               // 历史行下标 → 订单号
double g_his_pnl[MAX_ROWS];                  // 历史行下标 → 已实现盈亏
int    g_his_total_all = 0;                  // 账户历史总条数（用于提示截断）
double g_his_sum = 0;                        // 当前显示范围内的盈亏合计
//--- 采集已平仓历史（按平仓时间倒序，最近在前）---------------------------------------------
void 历史_采集()
  {
   int n = 0;
   g_his_sum = 0;
   g_his_total_all = 0;
   int total = OrdersHistoryTotal();
   for(int i = total - 1; i >= 0 && n < MAX_ROWS && n < g_hist_limit; i--)
     {
      if(!OrderSelect(i, SELECT_BY_POS, MODE_HISTORY)) continue;
      if(OrderType() > OP_SELL) continue;                                                     // 只要买卖单
      if(OrderCloseTime() == 0) continue;                                                      // 必须已平仓
      g_his_total_all++;
      if(OrderSymbol() != Symbol()) continue;                                                  // 只列本品种
      double pnl = OrderProfit() + OrderSwap() + OrderCommission();
      g_his_ticket[n] = OrderTicket();
      g_his_pnl[n]    = pnl;
      g_his_sum = g_his_sum + pnl;
      n++;
     }
   g_rows_total = n;
  }
//--- 显示上限（与 MAX_ROWS 取小者，供状态栏文案用）------------------------------------------
int 历史_显示上限()
  {
   return (int)MathMin(g_hist_limit, MAX_ROWS);                                             // 显式收窄，避免类型转换警告
  }
//--- 装载历史页列定义---------------------------------------------------------------------
void mod_平仓_装载列()
  {
   string nm[9];
   int    wd[9];
   int    al[9];
   nm[0]="单号";    wd[0]=56;  al[0]=ALIGN_CENTER;                                            // 订单号
   nm[1]="方向";    wd[1]=34;  al[1]=ALIGN_CENTER;                                            // 多/空
   nm[2]="品种";    wd[2]=66;  al[2]=ALIGN_CENTER;                                            // 品种
   nm[3]="手数";    wd[3]=42;  al[3]=ALIGN_CENTER;                                            // 手数
   nm[4]="开仓价";  wd[4]=70;  al[4]=ALIGN_RIGHT;                                             // 开仓价
   nm[5]="平仓价";  wd[5]=70;  al[5]=ALIGN_RIGHT;                                             // 平仓价
   nm[6]="平仓时间"; wd[6]=104; al[6]=ALIGN_CENTER;                                            // 时间
   nm[7]="盈亏";    wd[7]=64;  al[7]=ALIGN_RIGHT;                                             // 已实现盈亏
   nm[8]="备注";    wd[8]=140; al[8]=ALIGN_LEFT;                                              // 可编辑
   table_设列(9, nm, wd, al);
  }
//--- 填充可视行缓冲-----------------------------------------------------------------------
void mod_平仓_刷新()
  {
   历史_采集();
   for(int r = 0; r < g_vis_rows; r++)
     {
      int d = g_scroll + r;
      if(d >= g_rows_total)
        {
         for(int c = 0; c < g_cols; c++) table_填缓冲("", CLR_TEXT, r, c);
         continue;
        }
      int tk = g_his_ticket[d];
      if(!OrderSelect(tk, SELECT_BY_TICKET))
        {
         for(int k = 0; k < g_cols; k++) table_填缓冲("", CLR_TEXT, r, k);
         continue;
        }
      double pnl = g_his_pnl[d];
      color pc = (pnl >= 0) ? CLR_PROFIT : CLR_LOSS;
      table_填缓冲(IntegerToString(tk),              CLR_TEXT,     r, 0);                       // 单号
      table_填缓冲(方向文本(OrderType()),             pc,           r, 1);                       // 方向
      table_填缓冲(OrderSymbol(),                    CLR_TEXT,     r, 2);                       // 品种
      table_填缓冲(DoubleToString(OrderLots(), 2),   CLR_TEXT,     r, 3);                       // 手数
      table_填缓冲(价格文本(OrderOpenPrice()),        CLR_TEXT,     r, 4);                       // 开仓价
      table_填缓冲(价格文本(OrderClosePrice()),       CLR_TEXT,     r, 5);                       // 平仓价
      table_填缓冲(时间文本(OrderCloseTime()),      CLR_TEXT_DIM, r, 6);                       // 平仓时间
      table_填缓冲(盈亏文本(pnl),                    pc,           r, 7);                       // 盈亏
      table_填缓冲(取单备注(tk),                     CLR_TEXT,     r, 8);                       // 备注
     }
   table_刷新();
   提示(StringFormat("已平仓 %d 单（本品种共 %d 单，显示上限 %d）| 盈亏合计 %s | 点备注列可直接编辑",
                      g_rows_total, g_his_total_all, 历史_显示上限(), 盈亏文本(g_his_sum)));
  }
//--- 时间格式化（历史表用）-----------------------------------------------------------------
string 时间文本(datetime t)
  {
   return TimeToString(t, TIME_DATE | TIME_MINUTES);                                          // 年月日 时分
  }
//--- 历史页工具栏按钮-----------------------------------------------------------------------
void mod_平仓_按钮(int idx)
  {
   if(idx == 0) { mod_平仓_刷新(); 提示("历史已刷新"); }
   else if(idx == 1) 历史_导出CSV();
   else if(idx == 2) 历史_清理备注();
   else if(idx == 3) { g_hist_limit = g_hist_limit + 100; mod_平仓_刷新(); 提示("已放宽显示上限"); }
   else 提示("该按钮无操作");
   ChartRedraw();
  }
//--- 导出当前已平仓列表为 CSV（Excel 可直接打开）---------------------------------------------
void 历史_导出CSV()
  {
   if(!数据目录就绪()) return;
   string fname = SP_DATA_DIR + SP_FILE_EXPORT + Symbol() + "_" + StrTime() + ".CSV";
   int fh = FileOpen(fname, FILE_WRITE | FILE_CSV | FILE_ANSI, ',');
   if(fh == INVALID_HANDLE) { 提示(StringFormat("导出失败 err=%d", GetLastError())); return; }
   FileWrite(fh, "单号", "方向", "品种", "手数", "开仓价", "平仓价", "开仓时间", "平仓时间", "盈亏", "平仓原因", "备注");
   for(int i = 0; i < g_rows_total; i++)
     {
      int tk = g_his_ticket[i];
      if(!OrderSelect(tk, SELECT_BY_TICKET)) continue;
      FileWrite(fh, IntegerToString(tk),
                方向文本(OrderType()),
                OrderSymbol(),
                DoubleToString(OrderLots(), 2),
                价格文本(OrderOpenPrice()),
                价格文本(OrderClosePrice()),
                时间文本(OrderOpenTime()),
                时间文本(OrderCloseTime()),
                盈亏文本(g_his_pnl[i]),
                OrderComment(),
                取单备注(tk));
     }
   FileClose(fh);
   提示(StringFormat("已导出 %d 条到 Files\\%s%s", g_rows_total, SP_DATA_DIRNAME, "\\" + SP_FILE_EXPORT + Symbol()));
  }
//--- 文件名用的紧凑时间戳-------------------------------------------------------------------
string StrTime()
  {
   string s = TimeToString(TimeCurrent(), TIME_DATE | TIME_MINUTES);                           // 含分隔符
   StringReplace(s, ".", "");
   StringReplace(s, ":", "");
   StringReplace(s, " ", "_");
   StringReplace(s, "/", "-");
   return s;
  }
//--- 清理本品种历史里已不存在订单的备注（防止文件膨胀）-----------------------------------------
void 历史_清理备注()
  {
   int before = g_memo_cnt;
   for(int i = g_memo_cnt - 1; i >= 0; i--)
     {
      int tk = g_memo_ticket[i];
      if(OrderSelect(tk, SELECT_BY_TICKET)) continue;                                          // 订单仍在，保留
      for(int k = i; k < g_memo_cnt - 1; k++)                                                  // 否则前移删除
        {
         g_memo_ticket[k] = g_memo_ticket[k + 1];
         g_memo_text[k]   = g_memo_text[k + 1];
        }
      g_memo_cnt--;
     }
   写备注文件();
   提示(StringFormat("备注清理完成：%d → %d 条", before, g_memo_cnt));
   mod_平仓_刷新();
  }
//--- 历史页单元格事件-----------------------------------------------------------------------
void mod_平仓_单元格(int drow, int col, bool right)
  {
   if(right) return;                                                                            // 右键交回 MT4 系统菜单，面板不处理
   if(drow < 0 || drow >= g_rows_total) return;
   int tk = g_his_ticket[drow];
   if(col == 8)                                                                                 // 备注列直接编辑
     {
      table_行内编辑("memo", drow, 8, 取单备注(tk));
      提示(StringFormat("单号 %d 备注：输入后回车保存", tk));
     }
   // 右键不接管（MT4 图表右键弹系统菜单）。编辑备注点「备注」列；清空备注把该列改成空再回车。
  }
#endif
// 已平仓模块结束标记。