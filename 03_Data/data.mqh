// StrategyPanel v1 数据层。职责：结构体定义 + CSV 读写 + 断电重启恢复 + 备注/平仓策略映射。
// 落盘位置：MQL4\Files\策略面板数据\ 下三个 CSV（策略计划、持仓平仓策略、订单备注）。
// 恢复链路：OnInit → 数据_读全部() 读三个文件 → 各模块 OnTimer 按 ticket 重新挂上平仓策略。
// 修改入口：加字段要同步改本文件的 写策略/读策略 两处顺序（列顺序即字段顺序，改动会导致旧文件错位）。
// 编码约定：FILE_CSV + FILE_ANSI，逗号分隔，bool 存 0/1，datetime 存 long，价格存字符串再转 double。
#ifndef SP_DATA_MQH
#define SP_DATA_MQH
//--- 策略计划结构体（一行一条策略，对应 3.3 未开仓策略列表）--------------------------------
struct Strat
  {
   string name;        // 策略名称，同时作为开仓备注前缀
   int    fam;         // 因子族 FAM_（趋势/动量/波动/回归/形态/到价）
   int    factor;      // 族内因子号（含义随 fam 变化，见 factors.mqh）
   double p1;          // 因子参数1（周期或触发价）
   double p2;          // 因子参数2（周期或阈值）
   int    tf;          // 计算所用周期 PERIOD_
   int    dir;         // 允许方向 DIR_
   double lots;        // 手数
   int    magic;       // 魔术号（一策略一单，靠它找单）
   bool   enable;      // 是否启用
   int    exit_type;   // 平仓策略 EXIT_
   double sl_pts;      // 止损点数
   double tp_pts;      // 止盈点数
   double trail_pts;   // 移动止损点数
   int    close_mins;  // 限时平仓分钟
   string reason;      // 开单原因理由，写入订单 comment
   datetime last_open; // 上次开仓时刻（同 K 线只开一次）
  };
Strat  g_strat[MAX_STRAT];                      // 策略计划缓冲
int    g_strat_cnt = 0;                          // 策略条数
int      g_exit_ticket[MAX_EXIT_MAP];            // 持仓单号
int      g_exit_type [MAX_EXIT_MAP];             // 该单指定平仓策略
double   g_exit_p1   [MAX_EXIT_MAP];             // 参数1（点/分钟，随策略类型解释）
double   g_exit_p2   [MAX_EXIT_MAP];             // 参数2
int      g_exit_cnt  = 0;                        // 映射条数
int      g_memo_ticket[MAX_MEMO_MAP];            // 订单号（持仓或已平仓均可）
string   g_memo_text [MAX_MEMO_MAP];             // 备注文字
int      g_memo_cnt  = 0;                        // 备注条数
//--- 确保数据目录存在（FileOpen 写多级路径时 MT4 会自动建目录，这里只做兼容处理）------------------
bool 数据目录就绪()
  {
   if(FileIsExist(SP_DATA_DIRNAME)) return true;                                          // 已是目录则直接返回
   int h = FileOpen(SP_DATA_DIR + "init.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);          // 写占位文件触发建目录
   if(h == INVALID_HANDLE) { 提示("数据目录创建失败，请检查 Files 权限"); return false; }
   FileClose(h);
   return true;
  }
//=================== 策略计划 CSV ===================
void 写策略文件()
  {
   if(!数据目录就绪()) return;
   int fh = FileOpen(SP_DATA_DIR + SP_FILE_PLAN, FILE_WRITE | FILE_CSV | FILE_ANSI, ',');  // 覆盖写
   if(fh == INVALID_HANDLE) { 提示("策略文件写入失败"); return; }
   FileWrite(fh, "SP2", IntegerToString(g_strat_cnt));                                    // 首行：版本 + 条数（SP2 起含因子族）
   for(int i = 0; i < g_strat_cnt; i++)
     {
      FileWrite(fh, g_strat[i].name,                                                      // 1 名称
                IntegerToString(g_strat[i].fam),                                          // 2 因子族
                IntegerToString(g_strat[i].factor),                                       // 3 族内因子
                DoubleToString(g_strat[i].p1, 5),                                         // 4 参数1
                DoubleToString(g_strat[i].p2, 5),                                         // 5 参数2
                IntegerToString(g_strat[i].tf),                                           // 6 周期
                IntegerToString(g_strat[i].dir),                                          // 7 方向
                DoubleToString(g_strat[i].lots, 2),                                       // 8 手数
                IntegerToString(g_strat[i].magic),                                        // 9 魔术号
                IntegerToString(g_strat[i].enable ? 1 : 0),                               // 10 启用
                IntegerToString(g_strat[i].exit_type),                                    // 11 平仓策略
                DoubleToString(g_strat[i].sl_pts, 0),                                     // 12 止损点
                DoubleToString(g_strat[i].tp_pts, 0),                                     // 13 止盈点
                DoubleToString(g_strat[i].trail_pts, 0),                                  // 14 移动止损点
                IntegerToString(g_strat[i].close_mins),                                   // 15 限时分钟
                g_strat[i].reason,                                                        // 16 开单原因
                IntegerToString((long)g_strat[i].last_open));                              // 17 上次开仓
     }
   FileClose(fh);
  }
//--- 旧 SP1 单因子(FACTOR_*) → 新(族,族内因子) 迁移映射，保证老数据不丢 ----------------------
void 旧因子迁移(int old_factor, int &fam, int &fid)
  {
   if(old_factor == FACTOR_MA)    { fam = FAM_TREND;      fid = T_MA_CROSS; }                   // 均线交叉
   else if(old_factor == FACTOR_RSI)    { fam = FAM_MOMENTUM; fid = M_RSI; }                     // RSI
   else if(old_factor == FACTOR_MACD)   { fam = FAM_TREND;      fid = T_MACD; }                  // MACD
   else if(old_factor == FACTOR_BANDS)  { fam = FAM_VOLATILITY; fid = V_BANDS_BREAK; }           // 布林突破
   else if(old_factor == FACTOR_PRICE)  { fam = FAM_LEVEL;      fid = L_PRICE; }                 // 到价
   else { fam = FAM_TREND; fid = T_MA_CROSS; }                                                    // 未知回落双均线
  }
void 读策略文件()
  {
   g_strat_cnt = 0;
   if(!FileIsExist(SP_DATA_DIR + SP_FILE_PLAN)) return;                                    // 首次运行无文件
   int fh = FileOpen(SP_DATA_DIR + SP_FILE_PLAN, FILE_READ | FILE_CSV | FILE_ANSI, ',');   // 只读
   if(fh == INVALID_HANDLE) { 提示("策略文件读取失败"); return; }
   string ver = FileReadString(fh);                                                        // 版本标记
   bool v2 = (ver == "SP2");                                                                // 新版含因子族字段
   if(ver != "SP1" && !v2) { FileClose(fh); return; }                                       // 未知版本则忽略
   int cnt = (int)StringToInteger(FileReadString(fh));                                      // 条数
   if(cnt > MAX_STRAT) cnt = MAX_STRAT;                                                     // 钳制
   for(int i = 0; i < cnt && !FileIsEnding(fh); i++)
     {
      g_strat[i].name        = FileReadString(fh);                                          // 名称
      if(v2)
        {
         g_strat[i].fam      = (int)StringToInteger(FileReadString(fh));                     // 因子族
         g_strat[i].factor   = (int)StringToInteger(FileReadString(fh));                     // 族内因子
        }
      else
        {
         int of = (int)StringToInteger(FileReadString(fh));                                  // SP1 旧单因子
         旧因子迁移(of, g_strat[i].fam, g_strat[i].factor);                                  // 迁移到族+因子
        }
      g_strat[i].p1          = StringToDouble(FileReadString(fh));                          // 参数1
      g_strat[i].p2          = StringToDouble(FileReadString(fh));                          // 参数2
      g_strat[i].tf          = (int)StringToInteger(FileReadString(fh));                    // 周期
      g_strat[i].dir         = (int)StringToInteger(FileReadString(fh));                    // 方向
      g_strat[i].lots        = StringToDouble(FileReadString(fh));                          // 手数
      g_strat[i].magic       = (int)StringToInteger(FileReadString(fh));                    // 魔术号
      g_strat[i].enable      = (StringToInteger(FileReadString(fh)) == 1);                  // 启用
      g_strat[i].exit_type   = (int)StringToInteger(FileReadString(fh));                    // 平仓策略
      g_strat[i].sl_pts      = StringToDouble(FileReadString(fh));                          // 止损
      g_strat[i].tp_pts      = StringToDouble(FileReadString(fh));                          // 止盈
      g_strat[i].trail_pts   = StringToDouble(FileReadString(fh));                          // 跟踪
      g_strat[i].close_mins  = (int)StringToInteger(FileReadString(fh));                    // 限时
      g_strat[i].reason      = FileReadString(fh);                                          // 原因
      g_strat[i].last_open   = (datetime)StringToInteger(FileReadString(fh));               // 上次开仓
      g_strat_cnt = i + 1;
     }
   FileClose(fh);
   if(!v2 && g_strat_cnt > 0) 写策略文件();                                                  // 旧文件读出后立即升级写回 SP2
  }
//=================== 持仓平仓策略 CSV ===================
void 写平仓文件()
  {
   if(!数据目录就绪()) return;
   int fh = FileOpen(SP_DATA_DIR + SP_FILE_EXIT, FILE_WRITE | FILE_CSV | FILE_ANSI, ',');
   if(fh == INVALID_HANDLE) { 提示("平仓策略写入失败"); return; }
   FileWrite(fh, "EX1", IntegerToString(g_exit_cnt));                                     // 版本 + 条数
   for(int i = 0; i < g_exit_cnt; i++)
      FileWrite(fh, IntegerToString(g_exit_ticket[i]),                                    // 单号
                IntegerToString(g_exit_type[i]),                                          // 策略
                DoubleToString(g_exit_p1[i], 0),                                          // 参数1
                DoubleToString(g_exit_p2[i], 0));                                         // 参数2
   FileClose(fh);
  }
void 读平仓文件()
  {
   g_exit_cnt = 0;
   if(!FileIsExist(SP_DATA_DIR + SP_FILE_EXIT)) return;
   int fh = FileOpen(SP_DATA_DIR + SP_FILE_EXIT, FILE_READ | FILE_CSV | FILE_ANSI, ',');
   if(fh == INVALID_HANDLE) return;
   string ver = FileReadString(fh);
   if(ver != "EX1") { FileClose(fh); return; }
   int cnt = (int)StringToInteger(FileReadString(fh));
   if(cnt > MAX_EXIT_MAP) cnt = MAX_EXIT_MAP;
   for(int i = 0; i < cnt && !FileIsEnding(fh); i++)
     {
      g_exit_ticket[i] = (int)StringToInteger(FileReadString(fh));
      g_exit_type[i]   = (int)StringToInteger(FileReadString(fh));
      g_exit_p1[i]     = StringToDouble(FileReadString(fh));
      g_exit_p2[i]     = StringToDouble(FileReadString(fh));
      g_exit_cnt = i + 1;
     }
   FileClose(fh);
  }
//=================== 订单备注 CSV ===================
void 写备注文件()
  {
   if(!数据目录就绪()) return;
   int fh = FileOpen(SP_DATA_DIR + SP_FILE_MEMO, FILE_WRITE | FILE_CSV | FILE_ANSI, ',');
   if(fh == INVALID_HANDLE) { 提示("备注文件写入失败"); return; }
   FileWrite(fh, "MM1", IntegerToString(g_memo_cnt));
   for(int i = 0; i < g_memo_cnt; i++)
      FileWrite(fh, IntegerToString(g_memo_ticket[i]), g_memo_text[i]);                    // 单号 + 备注
   FileClose(fh);
  }
void 读备注文件()
  {
   g_memo_cnt = 0;
   if(!FileIsExist(SP_DATA_DIR + SP_FILE_MEMO)) return;
   int fh = FileOpen(SP_DATA_DIR + SP_FILE_MEMO, FILE_READ | FILE_CSV | FILE_ANSI, ',');
   if(fh == INVALID_HANDLE) return;
   string ver = FileReadString(fh);
   if(ver != "MM1") { FileClose(fh); return; }
   int cnt = (int)StringToInteger(FileReadString(fh));
   if(cnt > MAX_MEMO_MAP) cnt = MAX_MEMO_MAP;
   for(int i = 0; i < cnt && !FileIsEnding(fh); i++)
     {
      g_memo_ticket[i] = (int)StringToInteger(FileReadString(fh));
      g_memo_text[i]   = FileReadString(fh);
      g_memo_cnt = i + 1;
     }
   FileClose(fh);
  }
//--- 逐字段拷贝策略（含 string 成员，避免结构体整体赋值的兼容性问题）--------------------------
void 复制策略字段(int dst, int src)
  {
   g_strat[dst].name       = g_strat[src].name;
   g_strat[dst].fam        = g_strat[src].fam;
   g_strat[dst].factor     = g_strat[src].factor;
   g_strat[dst].p1         = g_strat[src].p1;
   g_strat[dst].p2         = g_strat[src].p2;
   g_strat[dst].tf         = g_strat[src].tf;
   g_strat[dst].dir        = g_strat[src].dir;
   g_strat[dst].lots       = g_strat[src].lots;
   g_strat[dst].magic      = g_strat[src].magic;
   g_strat[dst].enable     = g_strat[src].enable;
   g_strat[dst].exit_type  = g_strat[src].exit_type;
   g_strat[dst].sl_pts     = g_strat[src].sl_pts;
   g_strat[dst].tp_pts     = g_strat[src].tp_pts;
   g_strat[dst].trail_pts  = g_strat[src].trail_pts;
   g_strat[dst].close_mins = g_strat[src].close_mins;
   g_strat[dst].reason     = g_strat[src].reason;
   g_strat[dst].last_open  = g_strat[src].last_open;
  }
//--- 一次性读取全部（OnInit 调用，断电重启后恢复现场）---------------------------------------
void 数据_读全部()
  {
   读策略文件();
   读平仓文件();
   读备注文件();
   提示(StringFormat("已恢复：策略 %d 条 / 平仓策略 %d 条 / 备注 %d 条", g_strat_cnt, g_exit_cnt, g_memo_cnt));
  }
//--- 一次性保存全部（按钮、关面板、OnDeinit 都会调，保证不丢数据）----------------------------
void 数据_写全部()
  {
   写策略文件();
   写平仓文件();
   写备注文件();
  }
//=================== 映射查询/写入 ===================
int 平仓映射下标(int ticket)
  {
   for(int i = 0; i < g_exit_cnt; i++)
      if(g_exit_ticket[i] == ticket) return i;                                             // 命中返回下标
   return -1;
  }
//--- 设置某张持仓单的平仓策略（新增或覆盖）-------------------------------------------------
void 设单平仓策略(int ticket, int etype, double p1, double p2)
  {
   int idx = 平仓映射下标(ticket);
   if(idx < 0)
     {
      if(g_exit_cnt >= MAX_EXIT_MAP) { 提示("平仓策略映射已满"); return; }
      idx = g_exit_cnt;
      g_exit_cnt++;
      g_exit_ticket[idx] = ticket;
     }
   g_exit_type[idx] = etype;                                                                // 覆盖策略类型
   g_exit_p1[idx]   = p1;
   g_exit_p2[idx]   = p2;
   写平仓文件();
  }
//--- 读取某张单的平仓策略，无记录时返回默认 ------------------------------------------------
int 取单平仓策略(int ticket, double &p1, double &p2)
  {
   int idx = 平仓映射下标(ticket);
   if(idx < 0) { p1 = DefaultSLPoints; p2 = DefaultTPPoints; return EXIT_FIXED; }            // 无记录用默认
   p1 = g_exit_p1[idx];
   p2 = g_exit_p2[idx];
   return g_exit_type[idx];
  }
//--- 订单已平仓后清理其平仓策略映射（避免文件无限增长）---------------------------------------
void 删单平仓策略(int ticket)
  {
   int idx = 平仓映射下标(ticket);
   if(idx < 0) return;
   for(int k = idx; k < g_exit_cnt - 1; k++)
     {
      g_exit_ticket[k] = g_exit_ticket[k + 1];
      g_exit_type[k]   = g_exit_type[k + 1];
      g_exit_p1[k]     = g_exit_p1[k + 1];
      g_exit_p2[k]     = g_exit_p2[k + 1];
     }
   g_exit_cnt--;
   写平仓文件();
  }
int 备注下标(int ticket)
  {
   for(int i = 0; i < g_memo_cnt; i++)
      if(g_memo_ticket[i] == ticket) return i;
   return -1;
  }
//--- 写备注（持仓页与已平仓页共用同一文件）--------------------------------------------------
void 设单备注(int ticket, string txt)
  {
   int idx = 备注下标(ticket);
   if(idx < 0)
     {
      if(g_memo_cnt >= MAX_MEMO_MAP) { 提示("备注条数已达上限"); return; }
      idx = g_memo_cnt;
      g_memo_cnt++;
      g_memo_ticket[idx] = ticket;
     }
   g_memo_text[idx] = txt;
   写备注文件();
  }
//--- 取备注（无记录返回空串）---------------------------------------------------------------
string 取单备注(int ticket)
  {
   int idx = 备注下标(ticket);
   if(idx < 0) return "";
   return g_memo_text[idx];
  }
//=================== 平仓策略名称工具 ===================
string 平仓策略名(int etype)
  {
   if(etype == EXIT_FIXED)     return "固定止损止盈";                                       // 1
   if(etype == EXIT_TRAIL)     return "移动止损";                                            // 2
   if(etype == EXIT_BREAKEVEN) return "保本止损";                                            // 3
   if(etype == EXIT_TIME)      return "限时平仓";                                            // 4
   if(etype == EXIT_MANUAL)    return "仅手动";                                              // 5
   return "未设置";
  }
//--- 旧单参数 因子名(int) 已删除：因子升级为「族+族内因子」两级，名称统一由 factors.mqh 提供。
string 方向名(int d)
  {
   if(d == DIR_LONG)  return "只做多";
   if(d == DIR_SHORT) return "只做空";
   return "双向";
  }
string 周期名(int tf)
  {
   if(tf == PERIOD_M1)  return "M1";
   if(tf == PERIOD_M5)  return "M5";
   if(tf == PERIOD_M15) return "M15";
   if(tf == PERIOD_M30) return "M30";
   if(tf == PERIOD_H1)  return "H1";
   if(tf == PERIOD_H4)  return "H4";
   if(tf == PERIOD_D1)  return "D1";
   if(tf == PERIOD_W1)  return "W1";
   if(tf == PERIOD_MN1) return "MN";
   return "当前";
  }
#endif
// 数据层结束标记。