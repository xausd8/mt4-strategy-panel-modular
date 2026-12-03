// StrategyPanel v1 · 模块三：策略计划列表（对应需求 3.3）。
// 职责：未开仓策略的列表管理；新增/编辑/删除/启停；开仓条件（因子族→族内因子）与平仓策略均可改；条件触发自动开仓。
// 列顺序：启停/名称/因子族/族内因子/参数1/参数2/周期/方向/手数/止损止盈/平仓策略/持仓/原因（共 13 列）。
// 三级子菜单：点「因子族」列 → 弹 6 个族；选族后点「族内因子」列 → 弹该族下的因子；选因子自动带默认参数并刷新参数说明。
// 一策略一单：magic = MagicBase + 行号，交易_扫描信号() 委托 因子信号() 判定方向，持仓状态实时回显。
// 编辑范式：点某列 → 弹出选择框（枚举/族/因子列）或行内输入框（数值/文本列）→ 立即 写策略文件() 落盘。
#ifndef SP_MOD_PLAN_MQH
#define SP_MOD_PLAN_MQH
//--- 装载策略页列定义---------------------------------------------------------------------
void mod_策略_装载列()
  {
   string nm[13];
   int    wd[13];
   int    al[13];
   nm[0]="启停";   wd[0]=32;  al[0]=ALIGN_CENTER;                                              // 是否启用
   nm[1]="策略名"; wd[1]=80;  al[1]=ALIGN_LEFT;                                               // 名称，可编辑
   nm[2]="因子族"; wd[2]=64;  al[2]=ALIGN_CENTER;                                             // 一级：族，点击弹族菜单
   nm[3]="族内因子"; wd[3]=76; al[3]=ALIGN_CENTER;                                            // 二级：因子，点击弹该族因子
   nm[4]="参数1"; wd[4]=46;  al[4]=ALIGN_CENTER;                                              // 触发条件参数1
   nm[5]="参数2"; wd[5]=46;  al[5]=ALIGN_CENTER;                                              // 触发条件参数2
   nm[6]="周期";   wd[6]=40;  al[6]=ALIGN_CENTER;                                             // 计算周期
   nm[7]="方向";   wd[7]=46;  al[7]=ALIGN_CENTER;                                             // 双向/多/空
   nm[8]="手数";   wd[8]=40;  al[8]=ALIGN_CENTER;                                             // 下单手数
   nm[9]="止损止盈"; wd[9]=70; al[9]=ALIGN_CENTER;                                            // 点数
   nm[10]="平仓策略"; wd[10]=74; al[10]=ALIGN_CENTER;                                         // 点击可改
   nm[11]="持仓"; wd[11]=46; al[11]=ALIGN_CENTER;                                             // 当前持仓单号
   nm[12]="开单原因"; wd[12]=110; al[12]=ALIGN_LEFT;                                          // 备注理由
   table_设列(13, nm, wd, al);
  }
//--- 参数是否按价格显示（到价族的 L_PRICE 用价格位数）--------------------------------------
bool 参数是价格(int fam, int fid)
  {
   return (fam == FAM_LEVEL && fid == L_PRICE);                                                // 仅到价触发填的是价格
  }
//--- 填充可视行缓冲-----------------------------------------------------------------------
void mod_策略_刷新()
  {
   g_rows_total = g_strat_cnt;
   for(int r = 0; r < g_vis_rows; r++)
     {
      int d = g_scroll + r;
      if(d >= g_rows_total)
        {
         for(int c = 0; c < g_cols; c++) table_填缓冲("", CLR_TEXT, r, c);
         continue;
        }
      int tk = 交易_按魔术号找单(g_strat[d].magic);                                             // 该策略当前持仓
      bool has = (tk != 0);
      int prc = 参数是价格(g_strat[d].fam, g_strat[d].factor) ? g_digits : 0;                    // 参数显示位数
      table_填缓冲(g_strat[d].enable ? "√" : "×",  g_strat[d].enable ? CLR_PROFIT : CLR_TEXT_DIM, r, 0);   // 启停
      table_填缓冲(g_strat[d].name,               CLR_WHITE,      r, 1);                        // 名称
      table_填缓冲(族名(g_strat[d].fam),           CLR_TEXT_HI,    r, 2);                        // 因子族
      table_填缓冲(因子名(g_strat[d].fam, g_strat[d].factor), CLR_TEXT, r, 3);                   // 族内因子
      table_填缓冲(DoubleToString(g_strat[d].p1, prc), CLR_TEXT,  r, 4);                        // 参数1
      table_填缓冲(DoubleToString(g_strat[d].p2, prc), CLR_TEXT,  r, 5);                        // 参数2
      table_填缓冲(周期名(g_strat[d].tf),          CLR_TEXT,       r, 6);                        // 周期
      table_填缓冲(方向名(g_strat[d].dir),         CLR_TEXT,       r, 7);                        // 方向
      table_填缓冲(DoubleToString(g_strat[d].lots, 2), CLR_TEXT,  r, 8);                        // 手数
      table_填缓冲(点数文本(g_strat[d].sl_pts) + "/" + 点数文本(g_strat[d].tp_pts), CLR_TEXT_DIM, r, 9); // 止损止盈
      table_填缓冲(平仓策略名(g_strat[d].exit_type), CLR_TEXT_HI, r, 10);                       // 平仓策略
      table_填缓冲(has ? IntegerToString(tk) : "无",  has ? CLR_WARN : CLR_TEXT_DIM, r, 11);     // 持仓
      table_填缓冲(g_strat[d].reason,             CLR_TEXT,       r, 12);                       // 原因
     }
   table_刷新();
   int on = 0;
   for(int i = 0; i < g_strat_cnt; i++) if(g_strat[i].enable) on++;                             // 统计启用数
   提示(StringFormat("策略 %d 条（启用 %d）| 点「因子族」选族 → 点「族内因子」选方法 | 已存 Files\\%s",
                      g_strat_cnt, on, SP_DATA_DIRNAME));
  }
//--- 新增一条默认策略（需求：各种策略各自开一单，先要有条目）-----------------------------------
void 策略_新增()
  {
   if(g_strat_cnt >= MAX_STRAT) { 提示(StringFormat("策略已达上限 %d 条", MAX_STRAT)); return; }
   int i = g_strat_cnt;
   g_strat_cnt++;
   g_strat[i].name       = StringFormat("策略%d", i + 1);                                       // 默认名
   g_strat[i].fam        = FAM_TREND;                                                           // 默认趋势族
   g_strat[i].factor     = T_MA_CROSS;                                                          // 默认双均线交叉
   因子默认参数(FAM_TREND, T_MA_CROSS, g_strat[i].p1, g_strat[i].p2);                             // 带出默认参数
   g_strat[i].tf         = PERIOD_M15;                                                          // 默认 M15
   g_strat[i].dir        = DIR_BOTH;                                                            // 默认双向
   g_strat[i].lots       = DefaultLots;                                                         // 默认手数
   g_strat[i].magic      = MagicBase + i;                                                       // 一策略一单
   g_strat[i].enable     = false;                                                               // 新增默认停用，防止误开仓
   g_strat[i].exit_type  = EXIT_FIXED;                                                          // 默认固定止损止盈
   g_strat[i].sl_pts     = DefaultSLPoints;
   g_strat[i].tp_pts     = DefaultTPPoints;
   g_strat[i].trail_pts  = DefaultTrailPoints;
   g_strat[i].close_mins = DefaultCloseMins;
   g_strat[i].reason     = "双均线金叉死叉顺势开仓";                                             // 开单原因理由
   g_strat[i].last_open  = 0;
   写策略文件();
   策略_选中(g_strat_cnt - 1);
   提示(StringFormat("已新增 %s（趋势族·双均线，默认停用；改方法点「因子族/族内因子」列）", g_strat[i].name));
  }
//--- 删除选中策略（有持仓时拒绝，防止脱管）---------------------------------------------------
void 策略_删除(int idx)
  {
   if(idx < 0 || idx >= g_strat_cnt) { 提示("请先选中要删除的策略行"); return; }
   if(交易_按魔术号找单(g_strat[idx].magic) != 0)
     {
      提示("该策略仍有持仓，请先平仓再删除");
      return;
     }
   for(int k = idx; k < g_strat_cnt - 1; k++) 复制策略字段(k, k + 1);                            // 前移覆盖
   g_strat_cnt--;
   写策略文件();
   g_sel_row = -1;
   mod_策略_刷新();
   提示(StringFormat("已删除第 %d 条策略并保存", idx + 1));
  }
//--- 启停切换-----------------------------------------------------------------------------
void 策略_切换启停(int idx)
  {
   if(idx < 0 || idx >= g_strat_cnt) return;
   g_strat[idx].enable = !g_strat[idx].enable;
   写策略文件();
   提示(StringFormat("%s 已%s", g_strat[idx].name, g_strat[idx].enable ? "启用，将自动扫描开仓" : "停用"));
   mod_策略_刷新();
  }
//--- 记下当前选中行（新增后自动选中用）------------------------------------------------------
void 策略_选中(int idx)
  {
   g_sel_row = idx;
   if(idx >= g_vis_rows) g_scroll = idx - g_vis_rows + 1;                                        // 保证选中行可见
   if(g_scroll < 0) g_scroll = 0;
  }
//--- 一级子菜单：因子族（点「因子族」列弹出）-------------------------------------------------
void 策略_弹族(int drow)
  {
   string items[FAM_COUNT];
   int    vals[FAM_COUNT];
   items[0]="趋势跟踪"; vals[0]=FAM_TREND;
   items[1]="动量";     vals[1]=FAM_MOMENTUM;
   items[2]="波动突破"; vals[2]=FAM_VOLATILITY;
   items[3]="均值回归"; vals[3]=FAM_REVERSION;
   items[4]="形态反转"; vals[4]=FAM_PATTERN;
   items[5]="到价网格"; vals[5]=FAM_LEVEL;
   列弹出("fam", drow, 2, items, vals, FAM_COUNT);
  }
//--- 二级子菜单：族内因子（点「族内因子」列，弹当前族下的因子）--------------------------------
void 策略_弹因子(int drow)
  {
   if(drow < 0 || drow >= g_strat_cnt) return;
   int fam = g_strat[drow].fam;
   int n = 族内因子数(fam);
   string items[FAM_MAXF];
   int    vals[FAM_MAXF];
   for(int i = 0; i < n && i < FAM_MAXF; i++)
     {
      items[i] = 因子名(fam, i + 1);
      vals[i]  = i + 1;
     }
   列弹出("fid", drow, 3, items, vals, n);
  }
//--- 周期列弹出选择------------------------------------------------------------------------
void 策略_弹周期(int drow)
  {
   string items[9];
   int    vals[9];
   items[0]="当前图"; vals[0]=0;
   items[1]="M1";    vals[1]=PERIOD_M1;
   items[2]="M5";    vals[2]=PERIOD_M5;
   items[3]="M15";   vals[3]=PERIOD_M15;
   items[4]="M30";   vals[4]=PERIOD_M30;
   items[5]="H1";    vals[5]=PERIOD_H1;
   items[6]="H4";    vals[6]=PERIOD_H4;
   items[7]="D1";    vals[7]=PERIOD_D1;
   items[8]="W1";    vals[8]=PERIOD_W1;
   列弹出("tf", drow, 6, items, vals, 9);
  }
//--- 方向列弹出选择------------------------------------------------------------------------
void 策略_弹方向(int drow)
  {
   string items[3];
   int    vals[3];
   items[0]="双向";   vals[0]=DIR_BOTH;
   items[1]="只做多"; vals[1]=DIR_LONG;
   items[2]="只做空"; vals[2]=DIR_SHORT;
   列弹出("dir", drow, 7, items, vals, 3);
  }
//--- 平仓策略列弹出选择（策略级，开仓时即刻生效）---------------------------------------------
void 策略_弹平仓(int drow)
  {
   string items[EXIT_COUNT];
   int    vals[EXIT_COUNT];
   items[0]="固定止损止盈"; vals[0]=EXIT_FIXED;
   items[1]="移动止损";     vals[1]=EXIT_TRAIL;
   items[2]="保本止损";     vals[2]=EXIT_BREAKEVEN;
   items[3]="限时平仓";     vals[3]=EXIT_TIME;
   items[4]="仅手动";       vals[4]=EXIT_MANUAL;
   列弹出("sexit", drow, 10, items, vals, EXIT_COUNT);
  }
//--- 通用：算出某列在面板上的坐标并弹框------------------------------------------------------
void 列弹出(string cb, int drow, int col, string &items[], int &vals[], int cnt)
  {
   if(drow < 0 || drow >= g_strat_cnt) return;
   int px = S(BASE_INSET);
   for(int c = 0; c < col && c < g_cols; c++) px = px + g_col_w[c];
   int py = g_body_top + (drow - g_scroll) * g_row_h;
   table_弹选择(cb, drow, col, px, py, items, vals, cnt);
  }
//--- 数值列弹出档位（手数、止损止盈用，避免键盘输入格式错）----------------------------------
void 策略_弹手数(int drow)
  {
   string items[6];
   int    vals[6];
   items[0]="0.01"; vals[0]=1;  items[1]="0.05"; vals[1]=5;  items[2]="0.10"; vals[2]=10;
   items[3]="0.20"; vals[3]=20; items[4]="0.50"; vals[4]=50; items[5]="1.00"; vals[5]=100;
   列弹出("lots", drow, 8, items, vals, 6);
  }
void 策略_弹止损止盈(int drow)
  {
   string items[5];
   int    vals[5];
   items[0]="100 / 200";  vals[0]=1;
   items[1]="200 / 400";  vals[1]=2;
   items[2]="300 / 600";  vals[2]=3;
   items[3]="500 / 1000"; vals[3]=4;
   items[4]="不设 SL/TP"; vals[4]=5;
   列弹出("sltp2", drow, 9, items, vals, 5);
  }
//--- 应用弹出选择结果（cb 标识列，val 选项值）----------------------------------------------
void 策略_应用选择(string cb, int drow, int val)
  {
   if(drow < 0 || drow >= g_strat_cnt) return;
   if(cb == "fam")
     {
      g_strat[drow].fam = val;                                                                  // 换族
      g_strat[drow].factor = 1;                                                                  // 默认落到该族第 1 个因子
      因子默认参数(val, 1, g_strat[drow].p1, g_strat[drow].p2);                                   // 带出默认参数
      提示(StringFormat("%s 因子族改为【%s】，已默认其首个因子；请再点「族内因子」列精调", g_strat[drow].name, 族名(val)));
     }
   else if(cb == "fid")
     {
      g_strat[drow].factor = val;                                                               // 换族内因子
      因子默认参数(g_strat[drow].fam, val, g_strat[drow].p1, g_strat[drow].p2);                    // 带出该因子默认参数
      提示(StringFormat("%s 方法改为【%s·%s】（参数已给默认，可点参数列改：%s）",
                        g_strat[drow].name, 族名(g_strat[drow].fam), 因子名(g_strat[drow].fam, val), 因子参数说明(g_strat[drow].fam, val)));
     }
   else if(cb == "tf")   { g_strat[drow].tf = val;   提示(StringFormat("%s 周期改为 %s", g_strat[drow].name, 周期名(val))); }
   else if(cb == "dir")  { g_strat[drow].dir = val;  提示(StringFormat("%s 方向改为 %s", g_strat[drow].name, 方向名(val))); }
   else if(cb == "sexit"){ g_strat[drow].exit_type = val; 提示(StringFormat("%s 平仓策略改为 %s", g_strat[drow].name, 平仓策略名(val))); }
   else if(cb == "lots") { g_strat[drow].lots = val / 100.0; 提示(StringFormat("%s 手数改为 %.2f", g_strat[drow].name, g_strat[drow].lots)); }
   else if(cb == "sltp")
     {
      if(val == 1) { g_strat[drow].sl_pts = 100; g_strat[drow].tp_pts = 200; }
      if(val == 2) { g_strat[drow].sl_pts = 200; g_strat[drow].tp_pts = 400; }
      if(val == 3) { g_strat[drow].sl_pts = 300; g_strat[drow].tp_pts = 600; }
      if(val == 4) { g_strat[drow].sl_pts = 500; g_strat[drow].tp_pts = 1000; }
      if(val == 5) { g_strat[drow].sl_pts = 0;   g_strat[drow].tp_pts = 0; }
      提示(StringFormat("%s 止损止盈改为 %s/%s 点", g_strat[drow].name, 点数文本(g_strat[drow].sl_pts), 点数文本(g_strat[drow].tp_pts)));
     }
   写策略文件();                                                                                 // 任何改动立即落盘
   mod_策略_刷新();
  }
//--- 策略页工具栏按钮（派发层已减 1，内部 0 基：0新增 1删除 2复制 3启停 4全停 5全启 6扫描 7保存）--
void mod_策略_按钮(int idx)
  {
   if(idx == 0)      策略_新增();
   else if(idx == 1) 策略_删除(g_sel_row);
   else if(idx == 2 && g_sel_row >= 0) 策略_复制(g_sel_row);                                       // 原右键功能
   else if(idx == 3 && g_sel_row >= 0) 策略_切换启停(g_sel_row);
   else if(idx == 4) { 全部停用(); }
   else if(idx == 5) { 全部启用(); }
   else if(idx == 6) { 交易_扫描信号(); 提示("已手动执行一次信号扫描"); }
   else if(idx == 7) { 数据_写全部(); 提示("策略已保存"); }
   else if(idx == 8) 策略_回测本策略(g_sel_row);
   else 提示("请先在表格中选中一行再操作");
   mod_策略_刷新();
   ChartRedraw();
  }
//--- 回测选中策略的因子方法：近 180 根样本内看信号→未来 5 根的方向胜率与净点数 ------------------
void 策略_回测本策略(int idx)
  {
   if(idx < 0 || idx >= g_strat_cnt) { 提示("请先选中一条策略"); return; }
   int tf = (g_strat[idx].tf > 0) ? g_strat[idx].tf : Period();
   int sigs = 0, win = 0;
   double net = 0;
   因子回测(g_strat[idx].fam, g_strat[idx].factor, g_strat[idx].p1, g_strat[idx].p2, tf, 180, 5, sigs, win, net);
   if(sigs == 0) { 提示(StringFormat("【%s·%s】近 180 根内无有效信号，样本不足或参数过严",
                                     族名(g_strat[idx].fam), 因子名(g_strat[idx].fam, g_strat[idx].factor))); return; }
   double rate = (double)win / sigs * 100.0;                                                      // 方向胜率
   提示(StringFormat("回测【%s·%s】近180根(看未来5根)：信号 %d 次 | 方向胜率 %.1f%% | 累计净点数 %+.0f 点",
                     g_strat[idx].name, 因子名(g_strat[idx].fam, g_strat[idx].factor), sigs, rate, net));
  }
//--- 一键全部停用（挂机前收口用）-----------------------------------------------------------
void 全部停用()
  {
   for(int i = 0; i < g_strat_cnt; i++) g_strat[i].enable = false;
   写策略文件();
   提示("已全部停用");
  }
//--- 一键全部启用-------------------------------------------------------------------------
void 全部启用()
  {
   for(int i = 0; i < g_strat_cnt; i++) g_strat[i].enable = true;
   写策略文件();
   提示("已全部启用，将按因子自动开仓");
  }
//--- 策略页单元格事件（族/因子/枚举列弹选择，文本/数值列走行内编辑）---------------------------
void mod_策略_单元格(int drow, int col, bool right)
  {
   if(right) return;                                                                             // 右键交回 MT4 系统菜单，面板不处理
   if(drow < 0 || drow >= g_strat_cnt) return;
   if(col == 0)      { 策略_切换启停(drow); return; }
   if(col == 1)      { table_行内编辑("strname", drow, 1, g_strat[drow].name); 提示("输入策略名后回车"); return; }
   if(col == 2)      { 策略_弹族(drow);     return; }                                            // 一级：族
   if(col == 3)      { 策略_弹因子(drow);   return; }                                            // 二级：族内因子
   if(col == 4 || col == 5)                                                                     // 参数直接键盘改
     {
      int prc = 参数是价格(g_strat[drow].fam, g_strat[drow].factor) ? g_digits : 0;
      string cur = (col == 4) ? DoubleToString(g_strat[drow].p1, prc) : DoubleToString(g_strat[drow].p2, prc);
      table_行内编辑("strp", drow, col, cur);
      提示(因子参数说明(g_strat[drow].fam, g_strat[drow].factor));
      return;
     }
   if(col == 6)      { 策略_弹周期(drow);   return; }
   if(col == 7)      { 策略_弹方向(drow);   return; }
   if(col == 8)      { 策略_弹手数(drow);   return; }
   if(col == 9)      { 策略_弹止损止盈(drow); return; }
   if(col == 10)     { 策略_弹平仓(drow);   return; }
   if(col == 11)     { 交易_平策略单(drow); mod_策略_刷新(); return; }
   if(col == 12)     { table_行内编辑("strreason", drow, 12, g_strat[drow].reason); 提示("输入开单原因后回车"); return; }
  }
//--- 复制策略（快速做多空对照实验）----------------------------------------------------------
void 策略_复制(int idx)
  {
   if(idx < 0 || idx >= g_strat_cnt) return;
   if(g_strat_cnt >= MAX_STRAT) { 提示("策略已满，无法复制"); return; }
   int n = g_strat_cnt;
   复制策略字段(n, idx);                                                                        // 逐字段拷贝
   g_strat[n].name = g_strat[idx].name + "副本";
   g_strat[n].magic = MagicBase + n;                                                            // 重新分配魔术号
   g_strat[n].enable = false;
   g_strat[n].last_open = 0;
   g_strat_cnt++;
   写策略文件();
   提示(StringFormat("已复制为 %s（魔术号 %d）", g_strat[n].name, g_strat[n].magic));
  }
//--- 原「策略_快捷动作」已删除：右键菜单在 MT4 图表上会与系统菜单冲突。
//--- 复制策略改由工具栏「复制」按钮调用 策略_复制()，平仓点「持仓」列，删除用工具栏「删除」按钮。
#endif
// 策略计划模块结束标记。