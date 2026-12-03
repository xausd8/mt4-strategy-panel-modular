// StrategyPanel v1 交易层。职责：下单/平仓、平仓策略执行引擎、因子信号计算。
// 调用链：OnTick → 交易_执行平仓() 遍历持仓按各自平仓策略动作；交易_扫描信号() 遍历启用策略尝试开仓。
// 修改入口：加平仓策略 → 在 交易_单平仓处理() 补一个分支 + config.mqh 加 EXIT_ 常量；加因子 → 在 交易_信号() 补分支。
// 约定：一律用「策略下标」而不是结构体引用传参，因为 MQL4 不允许数组元素按引用传递。
// 一策略一单：magic = MagicBase + 下标，靠 magic 找单，备注(comment)写明策略名与开单原因。
#ifndef SP_TRADE_MQH
#define SP_TRADE_MQH
//--- 按魔术号找当前持仓单号（0 表示该策略当前无持仓）---------------------------------------
int 交易_按魔术号找单(int magic)
  {
   for(int i = OrdersTotal() - 1; i >= 0; i--)                                              // 倒序，最近的先命中
     {
      if(!OrderSelect(i, SELECT_BY_POS, MODE_TRADES)) continue;
      if(OrderMagicNumber() != magic) continue;                                             // 忽略别的策略
      if(OrderSymbol() != Symbol()) continue;                                               // 忽略其他品种
      if(OrderType() != OP_BUY && OrderType() != OP_SELL) continue;                          // 只要市价单
      return OrderTicket();
     }
   return 0;
  }
//--- 规范化手数（贴合品种步长与上下限）-----------------------------------------------------
double 交易_规范手数(double lots)
  {
   double step = SymbolInfoDouble(Symbol(), SYMBOL_VOLUME_STEP);                            // 手数步长
   double mn   = SymbolInfoDouble(Symbol(), SYMBOL_VOLUME_MIN);                              // 最小手数
   double mx   = SymbolInfoDouble(Symbol(), SYMBOL_VOLUME_MAX);                              // 最大手数
   if(step <= 0) step = 0.01;
   if(lots < mn) lots = mn;
   if(lots > mx) lots = mx;
   double n = MathRound(lots / step) * step;                                                 // 对齐步长
   return NormalizeDouble(n, 2);
  }
//--- 由点数算价格（is_buy=true 时向上加，否则向下减）---------------------------------------
double 交易_加点(double price, double pts, bool is_buy)
  {
   double dist = pts * g_point;                                                              // 点 → 价格距离
   if(is_buy) return NormalizeDouble(price + dist, g_digits);
   return NormalizeDouble(price - dist, g_digits);
  }
//--- 开仓（idx 为策略下标；dir 用 OP_BUY/OP_SELL；触发描述写进订单备注）------------------------
bool 交易_开仓(int idx, int dir, string 触发描述)
  {
   if(idx < 0 || idx >= g_strat_cnt) return false;
   if(交易_按魔术号找单(g_strat[idx].magic) != 0) return false;                                // 已有持仓，一策略一单
   double lots = 交易_规范手数(g_strat[idx].lots);
   if(lots <= 0) { 提示("手数非法，请检查品种最小手数"); return false; }
   string cmt = g_strat[idx].name + "|" + 触发描述 + "|" + g_strat[idx].reason;                 // 备注即开单原因
   if(StringLen(cmt) > 180) cmt = StringSubstr(cmt, 0, 180);                                  // comment 长度保护
   double ret = -1;
   RefreshRates();                                                                            // 取最新报价
   if(dir == OP_BUY)
     {
      double op = Ask;
      double sl = (g_strat[idx].sl_pts > 0) ? 交易_加点(op, g_strat[idx].sl_pts, false) : 0;     // 多头止损在下方
      double tp = (g_strat[idx].tp_pts > 0) ? 交易_加点(op, g_strat[idx].tp_pts, true)  : 0;
      ret = OrderSend(Symbol(), OP_BUY, lots, op, SlippagePoints, sl, tp, cmt, g_strat[idx].magic, 0, CLR_PROFIT);
     }
   else
     {
      double op = Bid;
      double sl = (g_strat[idx].sl_pts > 0) ? 交易_加点(op, g_strat[idx].sl_pts, true)  : 0;     // 空头止损在上方
      double tp = (g_strat[idx].tp_pts > 0) ? 交易_加点(op, g_strat[idx].tp_pts, false) : 0;
      ret = OrderSend(Symbol(), OP_SELL, lots, op, SlippagePoints, sl, tp, cmt, g_strat[idx].magic, 0, CLR_LOSS);
     }
   int ticket = (int)ret;                                                                     // 显式收窄，避免类型转换警告
   if(ticket < 0)
     {
      提示(StringFormat("开仓失败 %s err=%d", g_strat[idx].name, GetLastError()));              // 报错可见，不静默
      return false;
     }
   g_strat[idx].last_open = iTime(Symbol(), (g_strat[idx].tf > 0) ? g_strat[idx].tf : Period(), 0); // 本 K 线不再重复开
   写策略文件();                                                                              // 落盘
   设单平仓策略(ticket, g_strat[idx].exit_type, g_strat[idx].sl_pts, g_strat[idx].tp_pts);      // 新单立即挂上平仓策略
   设单备注(ticket, g_strat[idx].reason);                                                     // 备注落盘
   提示(StringFormat("已开仓 %s %s %s 手 单号%d（原因：%s）", g_strat[idx].name, 方向文本(dir), DoubleToString(lots, 2), ticket, 触发描述));
   return true;
  }
//--- 手动开一张单（工具栏「开多/开空」用，不依赖策略表；不受 AllowAutoOpen 限制）---------------
void 交易_手动开仓(int dir, double lots)
  {
   double vol = 交易_规范手数(lots);
   string cmt = "面板手动开仓";
   RefreshRates();
   double ret = -1;
   if(dir == OP_BUY)
      ret = OrderSend(Symbol(), OP_BUY, vol, Ask, SlippagePoints, 交易_加点(Ask, DefaultSLPoints, false),
                      交易_加点(Ask, DefaultTPPoints, true), cmt, MagicBase + 999, 0, CLR_PROFIT);
   else
      ret = OrderSend(Symbol(), OP_SELL, vol, Bid, SlippagePoints, 交易_加点(Bid, DefaultSLPoints, true),
                      交易_加点(Bid, DefaultTPPoints, false), cmt, MagicBase + 999, 0, CLR_LOSS);
   int ticket = (int)ret;
   if(ticket < 0) { 提示(StringFormat("手动开仓失败 err=%d", GetLastError())); return; }
   设单平仓策略(ticket, EXIT_FIXED, DefaultSLPoints, DefaultTPPoints);                            // 手动单也纳管
   设单备注(ticket, "手动开仓，默认固定止损止盈");
   提示(StringFormat("已手动%s %s 手，单号%d", (dir == OP_BUY) ? "开多" : "开空", DoubleToString(vol, 2), ticket));
  }
//--- 平仓：失败时放宽滑点重试一次-----------------------------------------------------------
bool 交易_平仓(int ticket, string 理由)
  {
   if(!OrderSelect(ticket, SELECT_BY_TICKET)) return false;
   if(OrderCloseTime() != 0) return false;                                                    // 已平仓
   RefreshRates();
   double price = (OrderType() == OP_BUY) ? Bid : Ask;                                        // 平多按 Bid，平空按 Ask
   bool ok = OrderClose(ticket, OrderLots(), price, SlippagePoints, CLR_WARN);
   if(!ok)
      ok = OrderClose(ticket, OrderLots(), price, SlippagePoints * 2, CLR_WARN);                // 放宽滑点重试
   if(ok)
     {
      提示(StringFormat("已平仓 单号%d %s", ticket, 理由));
      删单平仓策略(ticket);                                                                   // 清映射，文件不膨胀
     }
   else
      提示(StringFormat("平仓失败 单号%d err=%d", ticket, GetLastError()));
   return ok;
  }
//--- 修改持仓单 SL/TP----------------------------------------------------------------------
bool 交易_改止损止盈(int ticket, double sl, double tp)
  {
   if(!OrderSelect(ticket, SELECT_BY_TICKET)) return false;
   sl = NormalizeDouble(sl, g_digits);
   tp = NormalizeDouble(tp, g_digits);
   bool ok = OrderModify(ticket, OrderOpenPrice(), sl, tp, 0, CLR_TEXT_HI);
   if(!ok) 提示(StringFormat("修改止损止盈失败 err=%d", GetLastError()));
   return ok;
  }
//--- 平掉某策略对应的持仓（工具栏/右键菜单用）-----------------------------------------------
void 交易_平策略单(int idx)
  {
   if(idx < 0 || idx >= g_strat_cnt) { 提示("未选中策略"); return; }
   int t = 交易_按魔术号找单(g_strat[idx].magic);
   if(t == 0) { 提示("该策略当前无持仓"); return; }
   交易_平仓(t, "面板平仓：" + g_strat[idx].name);
  }
//=================== 平仓策略执行引擎 ===================
//--- 单张持仓单按其平仓策略处理（p1/p2 含义随策略类型变化）-------------------------------------
void 交易_单平仓处理(int ticket, int etype, double p1, double p2)
  {
   if(!OrderSelect(ticket, SELECT_BY_TICKET)) return;
   if(OrderCloseTime() != 0) return;
   bool   buy = (OrderType() == OP_BUY);
   double op  = OrderOpenPrice();
   double cur = buy ? Bid : Ask;
   double profit_pts = (buy) ? (cur - op) / g_point : (op - cur) / g_point;                    // 当前盈利点数
   if(etype == EXIT_FIXED)                                                                    // 固定止损止盈：确保挂单存在
     {
      if((p1 > 0 && OrderStopLoss() == 0) || (p2 > 0 && OrderTakeProfit() == 0))
        {
         double sl = (p1 > 0) ? 交易_加点(op, p1, !buy) : OrderStopLoss();
         double tp = (p2 > 0) ? 交易_加点(op, p2, buy)  : OrderTakeProfit();
         交易_改止损止盈(ticket, sl, tp);
        }
     }
   else if(etype == EXIT_TRAIL)                                                               // 移动止损：盈利超阈值后按回撤点数跟
     {
      double trail = (p1 > 0) ? p1 : DefaultTrailPoints;
      if(profit_pts > trail)
        {
         double new_sl = buy ? NormalizeDouble(cur - trail * g_point, g_digits)
                             : NormalizeDouble(cur + trail * g_point, g_digits);
         bool better = buy ? (new_sl > OrderStopLoss())
                           : (OrderStopLoss() == 0 || new_sl < OrderStopLoss());
         if(better) 交易_改止损止盈(ticket, new_sl, OrderTakeProfit());
        }
     }
   else if(etype == EXIT_BREAKEVEN)                                                           // 保本：盈利达 p1 点后 SL 推到开仓价
     {
      double arm = (p1 > 0) ? p1 : 80;
      if(profit_pts >= arm && (buy ? OrderStopLoss() < op : (OrderStopLoss() == 0 || OrderStopLoss() > op)))
         交易_改止损止盈(ticket, op, OrderTakeProfit());
      if(profit_pts >= arm && MathAbs(cur - op) / g_point <= 1)                                 // 已保本又跌回开仓价附近
         交易_平仓(ticket, "保本位回落立即平仓");
     }
   else if(etype == EXIT_TIME)                                                                // 限时：持仓超过分钟数平仓
     {
      int mins = (int)((p1 > 0) ? p1 : DefaultCloseMins);
      if((TimeCurrent() - OrderOpenTime()) >= mins * 60)
         交易_平仓(ticket, StringFormat("限时 %d 分钟到期", mins));
     }
   // EXIT_MANUAL：不做任何自动动作，等用户右键快捷平仓
  }
//--- 遍历所有被面板纳管的持仓单执行平仓策略--------------------------------------------------
void 交易_执行平仓()
  {
   if(!AllowAutoClose) return;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      if(!OrderSelect(i, SELECT_BY_POS, MODE_TRADES)) continue;
      if(OrderSymbol() != Symbol()) continue;
      if(OrderType() != OP_BUY && OrderType() != OP_SELL) continue;
      int ticket = OrderTicket();
      int idx = 平仓映射下标(ticket);
      if(idx < 0) continue;                                                                   // 未纳管的单绝不动
      交易_单平仓处理(ticket, g_exit_type[idx], g_exit_p1[idx], g_exit_p2[idx]);
     }
  }
//=================== 因子信号 ===================
//--- 历史 K 线是否够算（不足则返回真，调用方跳过，避免读到 0 价）--------------------------------
bool Bars_不足(int tf)
  {
   return (iBars(Symbol(), tf) < 60);
  }
//--- 返回 1 做多 / -1 做空 / 0 无信号，desc 输出触发描述（委托因子库，开单原因理由）-----------
//--- 实盘取 index=1（最近已完成K）判定，规避未收盘 K 线的信号漂移。
int 交易_信号(int idx, string &desc)
  {
   if(idx < 0 || idx >= g_strat_cnt) return 0;
   int tf = (g_strat[idx].tf > 0) ? g_strat[idx].tf : Period();
   if(Bars_不足(tf)) return 0;
   double strength = 0;
   string text = "";
   int sig = 因子信号(g_strat[idx].fam, g_strat[idx].factor, g_strat[idx].p1, g_strat[idx].p2, tf, 1, g_strat[idx].dir, strength, text);
   desc = (sig != 0 && StringLen(text) > 0) ? text : StringFormat("%s-%s 无信号", 族名(g_strat[idx].fam), 因子名(g_strat[idx].fam, g_strat[idx].factor));
   return sig;
  }
//--- 扫描全部启用策略，按方向限制尝试开仓（同一根 K 线每策略最多一次）----------------------------
void 交易_扫描信号()
  {
   if(!AllowAutoOpen) return;
   for(int i = 0; i < g_strat_cnt; i++)
     {
      if(!g_strat[i].enable) continue;                                                        // 未启用跳过
      int tf = (g_strat[i].tf > 0) ? g_strat[i].tf : Period();
      datetime bar0 = iTime(Symbol(), tf, 0);
      if(g_strat[i].last_open == bar0) continue;                                              // 本 K 线已开过
      string desc = "";
      int sig = 交易_信号(i, desc);
      if(sig == 0) continue;
      int dir = (sig > 0) ? OP_BUY : OP_SELL;
      if(g_strat[i].dir == DIR_LONG && dir != OP_BUY)  continue;                               // 只做多时忽略空信号
      if(g_strat[i].dir == DIR_SHORT && dir != OP_SELL) continue;                               // 只做空时忽略多信号
      交易_开仓(i, dir, desc);
     }
  }
#endif
// 交易层结束标记。