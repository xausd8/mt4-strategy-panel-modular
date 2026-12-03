// StrategyPanel v1 · 模块四：行情分析与预测（对应需求 3.4）。
// 职责：对每条启用策略用数学方法算出未来走向，结果同时显示在面板表格和 K 线图形上。
// 计算模型：线性回归求斜率（方向）+ ATR 求波动（幅度）→ 外推 ForecastBars 根 K 线后的价格与置信度。
// 图形输出：SP_FCAST_PREFIX 前缀画趋势线/目标线/止损线，切页或关闭时整批删除，不污染图表。
// 修改入口：想改预测长度改 ForecastBars 输入参数；想换算法只改 预测_计算() 一个函数。
#ifndef SP_MOD_PREDICT_MQH
#define SP_MOD_PREDICT_MQH
#define PRED_WINDOW   34                        // 回归取样窗口（K 线根数）
#define PRED_BUCKETS  6                         // 形态分布直方图桶数
//--- 预测结果结构体（每条策略一份）-------------------------------------------------------
struct Pred
  {
   int      idx;        // 对应策略下标
   int      dir;        // 预测方向 1 多 / -1 空 / 0 观望
   double   slope;      // 每根 K 线价格变化（点）
   double   atr;        // 平均真实波幅（点）
   double   target;     // 外推目标价
   double   prob;       // 置信度 0~100
   int      bars_ahead; // 外推根数
   string   shape;      // 形态标签
   string   basis;      // 依据说明
  };
Pred   g_pred[MAX_STRAT];                      // 预测结果缓冲
int    g_pred_cnt = 0;                          // 本次有效预测条数
int    g_row_sum[PRED_BUCKETS];                 // 形态分布计数
double g_basis_max = 1;                         // 波动最大值
int    g_show_lines  = 1;                       // 是否在图上画预测线（0 关 1 开）
// 画线与柱状图的脏标记统一用 config.mqh 的 g_fcast_line / g_fcast_sig，切页时在那里复位。
//--- 预测页列定义-------------------------------------------------------------------------
void mod_预测_装载列()
  {
   string nm[10];
   int    wd[10];
   int    al[10];
   nm[0]="策略";   wd[0]=84;  al[0]=ALIGN_LEFT;                                                // 策略名
   nm[1]="方向";   wd[1]=40;  al[1]=ALIGN_CENTER;                                               // 预测方向
   nm[2]="斜率";   wd[2]=52;  al[2]=ALIGN_CENTER;                                               // 点/根
   nm[3]="ATR";   wd[3]=46;  al[3]=ALIGN_CENTER;                                                // 波动点
   nm[4]="目标价"; wd[4]=70;  al[4]=ALIGN_RIGHT;                                                // 外推目标
   nm[5]="幅度";   wd[5]=48;  al[5]=ALIGN_CENTER;                                               // 预计点距
   nm[6]="置信";   wd[6]=44;  al[6]=ALIGN_CENTER;                                               // 可信度
   nm[7]="形态";   wd[7]=64;  al[7]=ALIGN_CENTER;                                               // 走势形态
   nm[8]="根数";   wd[8]=40;  al[8]=ALIGN_CENTER;                                               // 外推长度
   nm[9]="依据";   wd[9]=130; al[9]=ALIGN_LEFT;                                                 // 计算依据
   table_设列(10, nm, wd, al);
  }
//--- 线性回归斜率（返回每根 K 线的价格变化，单位：点）---------------------------------------
double 预测_斜率(int tf, int shift0, int win)
  {
   if(iBars(Symbol(), tf) < win + shift0 + 2) return 0;                                        // 数据不足
   double sx = 0, sy = 0, sxy = 0, sxx = 0;
   for(int k = 0; k < win; k++)
     {
      double y = iClose(Symbol(), tf, shift0 + k);                                             // 收盘价序列
      sx = sx + k;
      sy = sy + y;
      sxy = sxy + k * y;
      sxx = sxx + (double)k * k;
     }
   double den = win * sxx - sx * sx;                                                           // 分母
   if(MathAbs(den) < 1e-10) return 0;                                                          // 防 0 除
   double b = (win * sxy - sx * sy) / den;                                                     // 每根价格增量
   return b / g_point;                                                                          // 换算成点
  }
//--- 回归拟合度 R²（0~1，越高说明趋势越规整）------------------------------------------------
double 预测_拟合(int tf, int shift0, int win, double slope_pts)
  {
   if(iBars(Symbol(), tf) < win + shift0 + 2) return 0;
   double mean = 0;
   for(int i = 0; i < win; i++) mean = mean + iClose(Symbol(), tf, shift0 + i);                  // 均值累加
   mean = mean / win;
   double ss_tot = 0, ss_res = 0;
   for(int j = 0; j < win; j++)
     {
      double y = iClose(Symbol(), tf, shift0 + j);
      double fit = mean + slope_pts * g_point * (j - (win - 1) / 2.0);                           // 回归拟合值
      ss_tot = ss_tot + (y - mean) * (y - mean);
      ss_res = ss_res + (y - fit) * (y - fit);
     }
   if(ss_tot < 1e-12) return 0;
   double r2 = 1.0 - ss_res / ss_tot;                                                          // 决定系数
   if(r2 < 0) r2 = 0;
   return r2;
  }
//--- 依据指标组合判定形态标签----------------------------------------------------------------
string 预测_形态(double slope, double atr_pts, double r2, double mom)
  {
   double strength = MathAbs(slope) / MathMax(atr_pts, 1);                                     // 斜率相对波动的强度
   if(r2 < 0.15) return "震荡整理";                                                             // 拟合差 → 震荡
   if(strength > 0.35 && r2 > 0.6 && mom > 0) return "加速上行";
   if(strength > 0.35 && r2 > 0.6 && mom < 0) return "加速下行";
   if(strength > 0.18 && slope > 0)  return "缓步上涨";
   if(strength > 0.18 && slope < 0)  return "缓步下跌";
   return "区间运行";
  }
//--- 动量（最近 3 根与之前 3 根的均价差，点）------------------------------------------------
double 预测_动量(int tf)
  {
   if(iBars(Symbol(), tf) < 8) return 0;
   double a = (iClose(Symbol(), tf, 0) + iClose(Symbol(), tf, 1) + iClose(Symbol(), tf, 2)) / 3.0;
   double b = (iClose(Symbol(), tf, 3) + iClose(Symbol(), tf, 4) + iClose(Symbol(), tf, 5)) / 3.0;
   return (a - b) / g_point;
  }
//--- 核心：对每条启用策略计算未来走向（数学外推 + 波动约束）------------------------------------
void 预测_计算()
  {
   g_pred_cnt = 0;
   for(int i = 0; i < PRED_BUCKETS; i++) g_row_sum[i] = 0;
   g_basis_max = 1;
   int win = PRED_WINDOW;
   int ahead = g_fcast_bars;
   if(ahead < 3) ahead = 3;
   if(ahead > 60) ahead = 60;
   for(int s = 0; s < g_strat_cnt && g_pred_cnt < MAX_STRAT; s++)
     {
      int tf = (g_strat[s].tf > 0) ? g_strat[s].tf : Period();
      double atr_pts = iATR(Symbol(), tf, 14, 1) / g_point;                                    // 用上一根 ATR，避免未收盘噪声
      if(atr_pts <= 0) continue;
      double slp = 预测_斜率(tf, 1, win);                                                       // 斜率（点/根）
      double r2  = 预测_拟合(tf, 1, win, slp);                                                   // 拟合度
      double mom = 预测_动量(tf);
      int tf_now = Period();
      double slp_now = 预测_斜率(tf_now, 1, win);                                                // 当前图斜率，供共振判定
      double move = slp * ahead;                                                                // 线性外推位移（点）
      double cap = atr_pts * MathSqrt((double)ahead) * 1.6;                                      // 随机游走波动上限
      if(move > cap)  move = cap;
      if(move < -cap) move = -cap;
      int dir = 0;
      if(MathAbs(slp) > atr_pts * 0.06 && r2 > 0.12) dir = (slp > 0) ? 1 : -1;                   // 斜率显著且有趋势性
      if(dir != 0 && slp_now != 0 && ((slp > 0) != (slp_now > 0))) dir = 0;                       // 多周期反向 → 观望
      if(dir != 0 && mom != 0 && ((mom > 0) != (slp > 0)) && MathAbs(mom) > atr_pts * 0.3) dir = 0; // 动量背离 → 观望
      //--- 因子投票共振：统计该策略所选方法近 win 根的多空信号次数，与趋势方向互相印证 ----------
      int vup = 0, vdn = 0;
      int vnet = 因子投票(g_strat[s].fam, g_strat[s].factor, g_strat[s].p1, g_strat[s].p2, tf, win, vup, vdn);
      int vsig = vup + vdn;
      if(dir == 0 && vsig >= 2 && MathAbs(vnet) >= 2) dir = (vnet > 0) ? 1 : -1;                   // 斜率无信号但因子一致 → 用因子方向
      double prob = r2 * 100.0;
      if(dir != 0)
        {
         if(vnet != 0 && ((dir > 0) == (vnet > 0))) prob *= 1.18;                                  // 趋势与因子同向 → 置信加成
         else if(vnet != 0 && ((dir > 0) != (vnet > 0))) prob *= 0.72;                             // 趋势与因子背离 → 置信打折
        }
      else prob *= 0.5;                                                                            // 观望置信折半
      if(prob > 100) prob = 100;
      double base = (dir >= 0) ? Ask : Bid;
      g_pred[g_pred_cnt].idx        = s;
      g_pred[g_pred_cnt].dir        = dir;
      g_pred[g_pred_cnt].slope      = slp;
      g_pred[g_pred_cnt].atr        = atr_pts;
      g_pred[g_pred_cnt].target     = base + dir * move * g_point;                               // 外推目标价
      g_pred[g_pred_cnt].bars_ahead = ahead;
      g_pred[g_pred_cnt].prob       = prob;                                                        // 置信度（含因子共振修正）
      g_pred[g_pred_cnt].shape      = 预测_形态(slp, atr_pts, r2, mom);
      g_pred[g_pred_cnt].basis      = StringFormat("%s·%s %s 斜率%.1f R2%.2f 因子多%d空%d",
                                    族名(g_strat[s].fam), 因子名(g_strat[s].fam, g_strat[s].factor), 周期名(tf), slp, r2, vup, vdn);
      int bkt = (int)(MathAbs(move) / MathMax(cap, 1) * PRED_BUCKETS);                            // 幅度分桶
      if(bkt >= PRED_BUCKETS) bkt = PRED_BUCKETS - 1;
      if(bkt < 0) bkt = 0;
      g_row_sum[bkt]++;
      if(MathAbs(move) > g_basis_max) g_basis_max = MathAbs(move);
      g_pred_cnt++;
     }
  }
//--- 填充预测表格缓冲----------------------------------------------------------------------
void mod_预测_刷新()
  {
   预测_计算();
   g_rows_total = g_pred_cnt;
   string shp_name[PRED_BUCKETS];
   shp_name[0]="极弱"; shp_name[1]="偏弱"; shp_name[2]="中等"; shp_name[3]="偏强"; shp_name[4]="很强"; shp_name[5]="极端"; // 柱标签
   for(int r = 0; r < g_vis_rows; r++)
     {
      int d = g_scroll + r;
      if(d >= g_pred_cnt)
        {
         for(int c = 0; c < g_cols; c++) table_填缓冲("", CLR_TEXT, r, c);
         continue;
        }
      color dc = CLR_TEXT_DIM;
      if(g_pred[d].dir > 0)  dc = CLR_PROFIT;
      if(g_pred[d].dir < 0)  dc = CLR_LOSS;
      string dir_txt = (g_pred[d].dir > 0) ? "看涨" : ((g_pred[d].dir < 0) ? "看跌" : "观望");
      double move_pts = (g_pred[d].target - ((g_pred[d].dir >= 0) ? Ask : Bid)) / g_point;
      table_填缓冲(g_strat[g_pred[d].idx].name,       CLR_WHITE,      r, 0);                      // 策略
      table_填缓冲(dir_txt,                           dc,             r, 1);                      // 方向
      table_填缓冲(DoubleToString(g_pred[d].slope, 1),dc,             r, 2);                      // 斜率
      table_填缓冲(DoubleToString(g_pred[d].atr, 0),  CLR_TEXT,       r, 3);                      // ATR
      table_填缓冲(g_pred[d].dir == 0 ? "-" : 价格文本(g_pred[d].target), dc, r, 4);              // 目标价
      table_填缓冲(DoubleToString(move_pts, 0) + "点", dc,             r, 5);                      // 幅度
      table_填缓冲(StringFormat("%.0f", g_pred[d].prob), CLR_TEXT,    r, 6);                      // 置信
      table_填缓冲(g_pred[d].shape,                   CLR_TEXT_HI,    r, 7);                      // 形态
      table_填缓冲(IntegerToString(g_pred[d].bars_ahead), CLR_TEXT,   r, 8);                      // 根数
      table_填缓冲(g_pred[d].basis,                   CLR_TEXT_DIM,   r, 9);                      // 依据
     }
   table_刷新();
   if(g_fcast_line != g_sel_row)                                                                // 选中行变了才重画预测线
     {
      g_fcast_line = g_sel_row;
      预测_画图形(g_sel_row);
     }
   int sig = g_pred_cnt * 7 + g_fcast_bars;
   for(int b = 0; b < PRED_BUCKETS; b++) sig = sig * 3 + g_row_sum[b];                           // 幅度分布指纹
   if(sig != g_fcast_sig)                                                                       // 分布变了才重画柱状图
     {
      g_fcast_sig = sig;
      预测_画条形图();
     }
   int up = 0, dn = 0, fl = 0;
   for(int i = 0; i < g_pred_cnt; i++)
     {
      if(g_pred[i].dir > 0) up++;
      else if(g_pred[i].dir < 0) dn++;
      else fl++;
     }
   提示(StringFormat("预测 %d 条：看涨 %d / 看跌 %d / 观望 %d | 依据=回归斜率+ATR 外推 %d 根 | 下方条形图为幅度分布",
                      g_pred_cnt, up, dn, fl, g_fcast_bars));
  }
//--- 面板下方的幅度分布条形图（用 Rect 画，非当前页时删除）-------------------------------------
void 预测_画条形图()
  {
   string keep = SP_PFX + "lbl";                                                                // 标签前缀
   删前缀(SP_PFX + "bar");
   删前缀(keep);
   if(g_tab != TAB_PREDICT || g_minimized) return;
   int rows = g_vis_rows;
   int bar_area_top = g_body_top + rows * g_row_h + S(2);
   int space = g_panel_h - g_status_h - bar_area_top;                                             // 条形图整块可用空间
   int avail = space - S(14);                                                                     // 扣掉底部标签占位高度
   if(avail < S(20)) return;                                                                      // 空间不足不画
   int bw = (g_panel_w - g_scroll_w - S(20)) / PRED_BUCKETS;
   if(bw < S(10)) return;
   int max_cnt = 1;
   for(int i = 0; i < PRED_BUCKETS; i++) if(g_row_sum[i] > max_cnt) max_cnt = g_row_sum[i];
   for(int k = 0; k < PRED_BUCKETS; k++)
     {
      int hgt = (int)((double)avail * g_row_sum[k] / max_cnt + 0.5);
      if(g_row_sum[k] > 0 && hgt < S(2)) hgt = S(2);
      int bx = S(10) + k * bw;
      if(hgt > 0)
         Rect(SP_PFX + "bar_" + IntegerToString(k), bx, bar_area_top + avail - hgt, bw - S(4), hgt, CLR_TAB_ON, CLR_GRID); // 柱体
      string shp[PRED_BUCKETS];
      shp[0]="极弱"; shp[1]="偏弱"; shp[2]="中等"; shp[3]="偏强"; shp[4]="很强"; shp[5]="极端";
      Lbl(SP_PFX + "lbl_" + IntegerToString(k), shp[k] + ":" + IntegerToString(g_row_sum[k]),
          bx, bar_area_top + avail + S(1), CLR_TEXT_DIM, g_font_size);                            // 柱标签
     }
  }
//--- 在 K 线上画预测趋势线（选中行才画，切页清干净）-------------------------------------------
void 预测_画图形(int drow)
  {
   删前缀(SP_FCAST_PREFIX);                                                                     // 先清旧线
   if(g_tab != TAB_PREDICT || g_show_lines == 0) return;                                        // 运行时开关决定，输入参数只作初始值
   if(drow < 0 || drow >= g_pred_cnt) return;
   int p = drow;
   datetime t0 = iTime(Symbol(), Period(), 0);
   datetime t1 = iTime(Symbol(), Period(), g_pred[p].bars_ahead);
   color  cl = (g_pred[p].dir > 0) ? CLR_PROFIT : ((g_pred[p].dir < 0) ? CLR_LOSS : CLR_TEXT_DIM);
   string trend = SP_FCAST_PREFIX + "trend";
   ObjectCreate(0, trend, OBJ_TREND, 0, t0, (g_pred[p].dir >= 0) ? Ask : Bid, t1, g_pred[p].target);
   ObjectSetInteger(0, trend, OBJPROP_COLOR, cl);
   ObjectSetInteger(0, trend, OBJPROP_WIDTH, 3);
   ObjectSetInteger(0, trend, OBJPROP_STYLE, STYLE_SOLID);
   ObjectSetInteger(0, trend, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, trend, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, trend, OBJPROP_HIDDEN, true);
   string tag = SP_FCAST_PREFIX + "txt";
   ObjectCreate(0, tag, OBJ_TEXT, 0, t1, g_pred[p].target);
   string dir_txt = (g_pred[p].dir > 0) ? "看涨" : ((g_pred[p].dir < 0) ? "看跌" : "观望");
   ObjectSetString(0, tag, OBJPROP_TEXT, StringFormat("%s %s 目标%s 置信%.0f%%",
                    g_strat[g_pred[p].idx].name, dir_txt, 价格文本(g_pred[p].target), g_pred[p].prob)); // 显式设文字
   ObjectSetInteger(0, tag, OBJPROP_COLOR, cl);
   ObjectSetInteger(0, tag, OBJPROP_FONTSIZE, g_font_size);
   ObjectSetString(0, tag, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, tag, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, tag, OBJPROP_HIDDEN, true);
   if(g_pred[p].dir != 0)
     {
      int sidx = g_pred[p].idx;
      double sp = g_strat[sidx].sl_pts;
      double tp = g_strat[sidx].tp_pts;
      double from = (g_pred[p].dir > 0) ? Ask : Bid;
      if(tp > 0)
        {
         double lv = from + g_pred[p].dir * tp * g_point;
         string tpn = SP_FCAST_PREFIX + "tp";
         ObjectCreate(0, tpn, OBJ_HLINE, 0, 0, lv);
         ObjectSetInteger(0, tpn, OBJPROP_COLOR, CLR_PROFIT);
         ObjectSetInteger(0, tpn, OBJPROP_STYLE, STYLE_DOT);
         ObjectSetInteger(0, tpn, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, tpn, OBJPROP_HIDDEN, true);
        }
      if(sp > 0)
        {
         double lv = from - g_pred[p].dir * sp * g_point;
         string sln = SP_FCAST_PREFIX + "sl";
         ObjectCreate(0, sln, OBJ_HLINE, 0, 0, lv);
         ObjectSetInteger(0, sln, OBJPROP_COLOR, CLR_LOSS);
         ObjectSetInteger(0, sln, OBJPROP_STYLE, STYLE_DOT);
         ObjectSetInteger(0, sln, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, sln, OBJPROP_HIDDEN, true);
        }
     }
   ChartRedraw();
  }
//--- 预测页工具栏按钮（顺序：0重算 1按预测开仓 2加长 3缩短 4显示线 5清画线）-------------------
void mod_预测_按钮(int idx)
  {
   if(idx == 0) { mod_预测_刷新(); 预测_画条形图(); 提示("已重新计算全部预测"); }
   else if(idx == 1) 预测_按选中开仓();                                                             // 原右键功能，改为按钮
   else if(idx == 2) { g_fcast_bars = g_fcast_bars + 6; mod_预测_刷新(); 预测_画条形图(); 提示(StringFormat("外推长度改为 %d 根", g_fcast_bars)); }
   else if(idx == 3) { g_fcast_bars = g_fcast_bars - 6; if(g_fcast_bars < 3) g_fcast_bars = 3; mod_预测_刷新(); 预测_画条形图(); 提示(StringFormat("外推长度改为 %d 根", g_fcast_bars)); }
   else if(idx == 4)
     {
      g_show_lines = (g_show_lines == 1) ? 0 : 1;
      if(g_show_lines == 0) 删前缀(SP_FCAST_PREFIX);
      else 预测_画图形(g_sel_row);
      提示(StringFormat("图上预测线已%s", (g_show_lines == 1) ? "显示" : "隐藏"));
     }
   else if(idx == 5)
     {
      删前缀(SP_FCAST_PREFIX);
      提示("已清除图表上的预测画线");
     }
   else 提示("该按钮无操作");
   ChartRedraw();
  }
//--- 预测页单元格事件：左键点某行 → 图上画该策略预测线（右键交回 MT4 系统菜单）-----------------
void mod_预测_单元格(int drow, int col, bool right)
  {
   if(right) return;                                                                            // 右键不接管，避免与 MT4 系统菜单冲突
   if(drow < 0 || drow >= g_pred_cnt) return;
   g_fcast_line = drow;                                                                           // 手动点行：强制重画
   预测_画图形(drow);
   提示(StringFormat("已绘制 %s 的预测：%s %d 根 → %s | 下单请用工具栏「按预测开仓」",
                     g_strat[g_pred[drow].idx].name, g_pred[drow].shape, g_pred[drow].bars_ahead, 价格文本(g_pred[drow].target)));
   ChartRedraw();
  }
//--- 按当前选中行的预测方向手动建仓（工具栏「按预测开仓」调用）--------------------------------
void 预测_按选中开仓()
  {
   if(g_sel_row < 0 || g_sel_row >= g_pred_cnt) { 提示("请先点选一行预测结果"); return; }
   int s = g_pred[g_sel_row].idx;
   if(g_pred[g_sel_row].dir == 0) { 提示("该策略当前判定为观望，不建仓"); return; }
   交易_开仓(s, (g_pred[g_sel_row].dir > 0) ? OP_BUY : OP_SELL, "面板按预测手动建仓");
   mod_预测_刷新();
  }
#endif
// 行情预测模块结束标记。