// StrategyPanel v1 · 因子库（量化方法层）。把业界公认的量化交易方法整理成「因子族 → 族内因子」两级。
// 依据（公开量化共识，非自造）：趋势跟踪(双均线/MACD/ADX/海龟唐奇安通道突破)、动量(RSI/ROC/随机KD/CCI)、
//   波动突破(布林带突破/布林收口张开/肯特纳ATR通道)、均值回归(布林触轨回归/偏离均线回归/RSI极值回归)、
//   形态反转(吞没/PinBar 锤子流星/分型)、到价网格(到价触发/网格间距)。
// 统一接口：因子信号(族,因子,p1,p2,周期,index,方向限制,&强度,&文本) 返回 +1做多 / -1做空 / 0无信号。
//   index 传 0=实时（用当前未走完K需自谨慎，默认用 1 已完成K判定），历史回算传对应已完成K序号（回测/预测/投票复用）。
// 强度 strength：0~1，用于多因子投票加权与预测置信度；文本 text：触发描述，开单时写进订单 comment 作为"开单原因理由"。
// 本文件不依赖任何外部库，只用 MQL4 内置指标函数(iMA/iMACD/iRSI/iADX/iStochastic/iCCI/iBands/iATR/iFractals)与价格序列。
// 修改入口：加因子 = 在对应族的 switch 里加一个 case + 因子名/默认参数两处补一条；加族 = 加 FAM_ 常量与一组 case。
#ifndef SP_FACTORS_MQH
#define SP_FACTORS_MQH
//=================== 因子族与族内因子枚举 ===================
#define FAM_TREND      1        // 族1 趋势跟踪
#define FAM_MOMENTUM   2        // 族2 动量
#define FAM_VOLATILITY 3        // 族3 波动突破
#define FAM_REVERSION  4        // 族4 均值回归
#define FAM_PATTERN    5        // 族5 形态反转
#define FAM_LEVEL      6        // 族6 到价网格
#define FAM_COUNT      6        // 因子族总数
#define FAM_MAXF       4        // 单族最大因子数（用于子菜单数组维度）
#define T_MA_CROSS    1         // 趋势-双均线交叉
#define T_MACD        2         // 趋势-MACD 交叉
#define T_ADX         3         // 趋势-ADX 强度定向
#define T_DONCHIAN    4         // 趋势-唐奇安通道突破(海龟)
#define M_RSI         1         // 动量-RSI 越阈值回升回落
#define M_ROC         2         // 动量-变动率穿越零轴
#define M_STOCH       3         // 动量-随机指标 %K/%D 低位高位交叉
#define M_CCI         4         // 动量-CCI 穿越 ±100
#define V_BANDS_BREAK  1        // 波动-布林带外轨突破
#define V_BANDS_SQUEEZE 2       // 波动-布林带收口后张开
#define V_KELTNER      3        // 波动-肯特纳 ATR 通道突破
#define R_BANDS_TOUCH  1        // 回归-布林触轨反向
#define R_MA_DIST      2        // 回归-价格偏离均线过远回归
#define R_RSI_EXTREME  3        // 回归-RSI 极端超买卖回归
#define P_ENGULF       1        // 形态-吞没形态
#define P_PINBAR       2        // 形态-PinBar 锤子/流星
#define P_FRACTAL      3        // 形态-分型突破
#define L_PRICE        1        // 到价-指定价触发
#define L_GRID         2        // 到价-网格间距触发
//=================== 名称与菜单辅助 ===================
string 族名(int fam)
  {
   if(fam == FAM_TREND)      return "趋势跟踪";
   if(fam == FAM_MOMENTUM)   return "动量";
   if(fam == FAM_VOLATILITY) return "波动突破";
   if(fam == FAM_REVERSION)  return "均值回归";
   if(fam == FAM_PATTERN)    return "形态反转";
   if(fam == FAM_LEVEL)      return "到价网格";
   return "未知族";
  }
int 族内因子数(int fam)
  {
   if(fam == FAM_TREND)      return 4;                                        // 双均线/MACD/ADX/唐奇安
   if(fam == FAM_MOMENTUM)   return 4;                                        // RSI/ROC/随机/CCI
   if(fam == FAM_VOLATILITY) return 3;                                        // 布林突破/收口张开/肯特纳
   if(fam == FAM_REVERSION)  return 3;                                        // 触轨回归/偏离均线/RSI极值
   if(fam == FAM_PATTERN)    return 3;                                        // 吞没/PinBar/分型
   if(fam == FAM_LEVEL)      return 2;                                        // 到价/网格
   return 0;
  }
string 因子名(int fam, int fid)
  {
   if(fam == FAM_TREND)
     {
      if(fid == T_MA_CROSS) return "双均线交叉";
      if(fid == T_MACD)     return "MACD交叉";
      if(fid == T_ADX)      return "ADX趋势定向";
      if(fid == T_DONCHIAN) return "唐奇安突破";
     }
   if(fam == FAM_MOMENTUM)
     {
      if(fid == M_RSI)    return "RSI阈值";
      if(fid == M_ROC)    return "ROC动量";
      if(fid == M_STOCH)  return "随机KD交叉";
      if(fid == M_CCI)    return "CCI±100";
     }
   if(fam == FAM_VOLATILITY)
     {
      if(fid == V_BANDS_BREAK)   return "布林外轨突破";
      if(fid == V_BANDS_SQUEEZE) return "布林收口张开";
      if(fid == V_KELTNER)       return "肯特纳ATR突破";
     }
   if(fam == FAM_REVERSION)
     {
      if(fid == R_BANDS_TOUCH) return "布林触轨回归";
      if(fid == R_MA_DIST)     return "偏离均线回归";
      if(fid == R_RSI_EXTREME) return "RSI极值回归";
     }
   if(fam == FAM_PATTERN)
     {
      if(fid == P_ENGULF)  return "吞没形态";
      if(fid == P_PINBAR)  return "PinBar";
      if(fid == P_FRACTAL) return "分型突破";
     }
   if(fam == FAM_LEVEL)
     {
      if(fid == L_PRICE) return "到价触发";
      if(fid == L_GRID)  return "网格间距";
     }
   return "未知因子";
  }
//--- 某因子参数的界面提示（子菜单/输入框标注用）---------------------------------------------
string 因子参数说明(int fam, int fid)
  {
   if(fam == FAM_TREND && fid == T_MA_CROSS) return "参数1=快均线周期 参数2=慢均线周期";
   if(fam == FAM_TREND && fid == T_MACD)     return "参数1=快线 参数2=慢线(信号线固定9)";
   if(fam == FAM_TREND && fid == T_ADX)      return "参数1=ADX周期 参数2=强度阈值(如25)";
   if(fam == FAM_TREND && fid == T_DONCHIAN) return "参数1=入场通道N 参数2=离场通道N";
   if(fam == FAM_MOMENTUM && fid == M_RSI)   return "参数1=RSI周期 参数2=超买超卖阈值(如30/70)";
   if(fam == FAM_MOMENTUM && fid == M_ROC)   return "参数1=ROC周期 参数2=触发幅度%";
   if(fam == FAM_MOMENTUM && fid == M_STOCH) return "参数1=%K周期 参数2=%D平滑";
   if(fam == FAM_MOMENTUM && fid == M_CCI)   return "参数1=CCI周期 参数2=阈值(默认100)";
   if(fam == FAM_VOLATILITY)                 return "参数1=周期 参数2=带宽倍数/ATR倍数";
   if(fam == FAM_REVERSION && fid == R_BANDS_TOUCH) return "参数1=布林周期 参数2=带宽倍数";
   if(fam == FAM_REVERSION && fid == R_MA_DIST)     return "参数1=均线周期 参数2=偏离ATR倍数";
   if(fam == FAM_REVERSION && fid == R_RSI_EXTREME) return "参数1=RSI周期 参数2=极端阈值(如20/80)";
   if(fam == FAM_PATTERN)                    return "参数1=形态影线倍数 参数2=最小实体占比%";
   if(fam == FAM_LEVEL && fid == L_PRICE)    return "参数1=做多触发价 参数2=做空触发价";
   if(fam == FAM_LEVEL && fid == L_GRID)     return "参数1=网格间距点数 参数2=中枢价(0=用现价)";
   return "参数1 / 参数2";
  }
//--- 选因子时给出的默认参数（减少用户填错）-----------------------------------------------
void 因子默认参数(int fam, int fid, double &p1, double &p2)
  {
   p1 = 14; p2 = 30;                                                                          // 兜底
   if(fam == FAM_TREND)
     {
      if(fid == T_MA_CROSS) { p1 = 10; p2 = 30; }
      if(fid == T_MACD)     { p1 = 12; p2 = 26; }
      if(fid == T_ADX)      { p1 = 14; p2 = 25; }
      if(fid == T_DONCHIAN) { p1 = 20; p2 = 10; }
     }
   else if(fam == FAM_MOMENTUM)
     {
      if(fid == M_RSI)    { p1 = 14; p2 = 30; }
      if(fid == M_ROC)    { p1 = 12; p2 = 2;  }
      if(fid == M_STOCH)  { p1 = 14; p2 = 3;  }
      if(fid == M_CCI)    { p1 = 20; p2 = 100;}
     }
   else if(fam == FAM_VOLATILITY)
     {
      if(fid == V_BANDS_BREAK)   { p1 = 20; p2 = 2;  }
      if(fid == V_BANDS_SQUEEZE) { p1 = 20; p2 = 2;  }
      if(fid == V_KELTNER)       { p1 = 20; p2 = 2;  }
     }
   else if(fam == FAM_REVERSION)
     {
      if(fid == R_BANDS_TOUCH)  { p1 = 20; p2 = 2;  }
      if(fid == R_MA_DIST)      { p1 = 50; p2 = 2;  }
      if(fid == R_RSI_EXTREME)  { p1 = 14; p2 = 20; }
     }
   else if(fam == FAM_PATTERN)
     {
      p1 = 2; p2 = 25;                                                                          // 影线倍数 / 实体占比%
     }
   else if(fam == FAM_LEVEL)
     {
      if(fid == L_PRICE) { p1 = 0; p2 = 0; }
      if(fid == L_GRID)  { p1 = 500; p2 = 0; }                                                  // 默认 500 点一格
     }
  }
//=================== 基础计算工具（全部按指定周期与 index，避免用当前图周期数组）===================
//--- 唐奇安通道：从 from 起连续 cnt 根已完成K的最高/最低（不含 index 本身）--------------------
void 通道高低(int tf, int index, int cnt, double &hi, double &lo)
  {
   hi = -DBL_MAX; lo = DBL_MAX;
   for(int k = 1; k <= cnt; k++)                                                               // index 前 cnt 根已完成K
     {
      double hh = iHigh(Symbol(), tf, index + k);
      double ll = iLow(Symbol(), tf, index + k);
      if(hh > hi) hi = hh;
      if(ll < lo) lo = ll;
     }
  }
//--- 布林带宽度（上轨-下轨）占中轨比例，判断收口/张开---------------------------------------
double 布林带宽比(int tf, int per, double dev, int index)
  {
   double mid = iBands(Symbol(), tf, per, dev, MODE_SMA, PRICE_CLOSE, MODE_MAIN, index);
   double up  = iBands(Symbol(), tf, per, dev, MODE_SMA, PRICE_CLOSE, MODE_UPPER, index);
   double dn  = iBands(Symbol(), tf, per, dev, MODE_SMA, PRICE_CLOSE, MODE_LOWER, index);
   if(MathAbs(mid) < 1e-12) return 0;
   return (up - dn) / mid;                                                                      // 带宽相对中轨占比
  }
//=================== 信号引擎（统一入口，供实盘/预测投票/回测复用）==========================
//--- 返回 +1做多 / -1做空 / 0无；strength 输出强度 0~1；text 输出触发描述 ---------------------
int 因子信号(int fam, int fid, double p1, double p2, int tf, int index, int dir_lim, double &strength, string &text)
  {
   strength = 0; text = "";
   if(tf <= 0) tf = Period();
   double atr = iATR(Symbol(), tf, 14, index) / g_point;                                        // 常用波动参照(点)
   if(atr <= 0) atr = 1;
   int close_idx = (index == 0) ? 1 : index;                                                    // 默认用已完成K(index=0→取1)避免未收盘噪声
   //========== 族1 趋势跟踪 ==========//
   if(fam == FAM_TREND)
     {
      if(fid == T_MA_CROSS)
        {
         int f = (int)MathMax(2.0, p1);
         int s = (int)MathMax((double)(f + 1), p2);
         double f0 = iMA(Symbol(), tf, f, 0, MODE_SMA, PRICE_CLOSE, close_idx);
         double f1 = iMA(Symbol(), tf, f, 0, MODE_SMA, PRICE_CLOSE, close_idx + 1);
         double s0 = iMA(Symbol(), tf, s, 0, MODE_SMA, PRICE_CLOSE, close_idx);
         double s1 = iMA(Symbol(), tf, s, 0, MODE_SMA, PRICE_CLOSE, close_idx + 1);
         double gap = MathAbs(f0 - s0) / (atr * g_point);                                        // 均线张开度按 ATR 归一
         strength = MathMin(1.0, gap);
         if(f1 <= s1 && f0 > s0) { text = StringFormat("MA%d金叉MA%d", f, s); return 1; }
         if(f1 >= s1 && f0 < s0) { text = StringFormat("MA%d死叉MA%d", f, s); return -1; }
        }
      else if(fid == T_MACD)
        {
         int fa = (int)MathMax(2.0, p1);
         int sl = (int)MathMax((double)(fa + 1), p2);
         double m0 = iMACD(Symbol(), tf, fa, sl, 9, PRICE_CLOSE, MODE_MAIN, close_idx);
         double m1 = iMACD(Symbol(), tf, fa, sl, 9, PRICE_CLOSE, MODE_MAIN, close_idx + 1);
         double sg0 = iMACD(Symbol(), tf, fa, sl, 9, PRICE_CLOSE, MODE_SIGNAL, close_idx);
         double sg1 = iMACD(Symbol(), tf, fa, sl, 9, PRICE_CLOSE, MODE_SIGNAL, close_idx + 1);
         strength = MathMin(1.0, MathAbs(m0 - sg0) / (atr * g_point));
         if(m1 <= sg1 && m0 > sg0) { text = StringFormat("MACD(%d,%d)金叉", fa, sl); return 1; }
         if(m1 >= sg1 && m0 < sg0) { text = StringFormat("MACD(%d,%d)死叉", fa, sl); return -1; }
        }
      else if(fid == T_ADX)
        {
         int per = (int)MathMax(5.0, p1);
         double thr = (p2 > 0) ? p2 : 25;
         double adx = iADX(Symbol(), tf, per, PRICE_CLOSE, MODE_MAIN, close_idx);
         double plus = iADX(Symbol(), tf, per, PRICE_CLOSE, MODE_PLUSDI, close_idx);
         double minus = iADX(Symbol(), tf, per, PRICE_CLOSE, MODE_MINUSDI, close_idx);
         strength = MathMin(1.0, adx / 50.0);
         if(adx >= thr && plus > minus) { text = StringFormat("ADX%.0f且+DI在上 趋势多", adx); return 1; }
         if(adx >= thr && minus > plus) { text = StringFormat("ADX%.0f且-DI在上 趋势空", adx); return -1; }
        }
      else if(fid == T_DONCHIAN)
        {
         int en = (int)MathMax(5.0, p1);
         double hi, lo;
         通道高低(tf, close_idx, en, hi, lo);                                                  // 前 en 根高低(不含当根)
         double c = iClose(Symbol(), tf, close_idx);
         strength = MathMin(1.0, MathAbs(c - hi) / (atr * g_point) + 0.5);
         if(c > hi) { text = StringFormat("唐奇安%d突破上轨", en); return 1; }
         if(c < lo) { text = StringFormat("唐奇安%d突破下轨", en); return -1; }
        }
     }
   //========== 族2 动量 ==========//
   else if(fam == FAM_MOMENTUM)
     {
      if(fid == M_RSI)
        {
         int per = (int)MathMax(2.0, p1);
         double lo = (p2 > 0 && p2 < 50) ? p2 : 30;
         double r0 = iRSI(Symbol(), tf, per, PRICE_CLOSE, close_idx);
         double r1 = iRSI(Symbol(), tf, per, PRICE_CLOSE, close_idx + 1);
         strength = MathMin(1.0, MathAbs(r0 - 50) / 50.0);
         if(r1 < lo && r0 >= lo)        { text = StringFormat("RSI自超卖%d回升", (int)lo); return 1; }
         if(r1 > 100 - lo && r0 <= 100 - lo) { text = StringFormat("RSI自超买%d回落", (int)(100 - lo)); return -1; }
        }
      else if(fid == M_ROC)
        {
         int per = (int)MathMax(2.0, p1);
         double th = (p2 > 0) ? p2 : 2;
         double c0 = iClose(Symbol(), tf, close_idx);
         double cb = iClose(Symbol(), tf, close_idx + per);
         double roc = (cb != 0) ? (c0 - cb) / cb * 100.0 : 0;
         double r1v = (iClose(Symbol(), tf, close_idx + 1) != 0) ? (iClose(Symbol(), tf, close_idx + 1) - iClose(Symbol(), tf, close_idx + 1 + per)) / iClose(Symbol(), tf, close_idx + 1 + per) * 100.0 : 0;
         strength = MathMin(1.0, MathAbs(roc) / (th * 2));
         if(r1v <= th && roc > th)  { text = StringFormat("ROC升破%.1f%%", th); return 1; }
         if(r1v >= -th && roc < -th){ text = StringFormat("ROC跌破-%.1f%%", th); return -1; }
        }
      else if(fid == M_STOCH)
        {
         int per = (int)MathMax(5.0, p1);
         int sm  = (int)MathMax(1.0, p2);
         double k0 = iStochastic(Symbol(), tf, per, sm, 3, MODE_SMA, (int)PRICE_CLOSE, MODE_MAIN, close_idx);
         double d0 = iStochastic(Symbol(), tf, per, sm, 3, MODE_SMA, (int)PRICE_CLOSE, MODE_SIGNAL, close_idx);
         double k1 = iStochastic(Symbol(), tf, per, sm, 3, MODE_SMA, (int)PRICE_CLOSE, MODE_MAIN, close_idx + 1);
         double d1 = iStochastic(Symbol(), tf, per, sm, 3, MODE_SMA, (int)PRICE_CLOSE, MODE_SIGNAL, close_idx + 1);
         strength = MathMin(1.0, (200 - k0 - d0) / 200.0);
         if(k1 <= d1 && k0 > d0 && k0 < 30) { text = "KD低位金叉"; return 1; }
         if(k1 >= d1 && k0 < d0 && k0 > 70) { text = "KD高位死叉"; return -1; }
        }
      else if(fid == M_CCI)
        {
         int per = (int)MathMax(5.0, p1);
         double thr = (p2 > 0) ? p2 : 100;
         double c0 = iCCI(Symbol(), tf, per, PRICE_TYPICAL, close_idx);
         double c1 = iCCI(Symbol(), tf, per, PRICE_TYPICAL, close_idx + 1);
         strength = MathMin(1.0, MathAbs(c0) / (thr * 2));
         if(c1 < -thr && c0 >= -thr) { text = StringFormat("CCI自-%.0f回升", thr); return 1; }
         if(c1 > thr && c0 <= thr)   { text = StringFormat("CCI自+%.0f回落", thr); return -1; }
        }
     }
   //========== 族3 波动突破 ==========//
   else if(fam == FAM_VOLATILITY)
     {
      if(fid == V_BANDS_BREAK)
        {
         int per = (int)MathMax(5.0, p1);
         double dev = (p2 > 0) ? p2 : 2;
         double up0 = iBands(Symbol(), tf, per, dev, MODE_SMA, PRICE_CLOSE, MODE_UPPER, close_idx);
         double dn0 = iBands(Symbol(), tf, per, dev, MODE_SMA, PRICE_CLOSE, MODE_LOWER, close_idx);
         double c0 = iClose(Symbol(), tf, close_idx);
         strength = MathMin(1.0, MathAbs(c0 - up0) / (atr * g_point) + 0.4);
         if(c0 > up0) { text = "收盘突破布林上轨"; return 1; }
         if(c0 < dn0) { text = "收盘跌破布林下轨"; return -1; }
        }
      else if(fid == V_BANDS_SQUEEZE)
        {
         int per = (int)MathMax(5.0, p1);
         double dev = (p2 > 0) ? p2 : 2;
         double w_now  = 布林带宽比(tf, per, dev, close_idx);
         double w_prev = 布林带宽比(tf, per, dev, close_idx + 1);
         double up0 = iBands(Symbol(), tf, per, dev, MODE_SMA, PRICE_CLOSE, MODE_UPPER, close_idx);
         double dn0 = iBands(Symbol(), tf, per, dev, MODE_SMA, PRICE_CLOSE, MODE_LOWER, close_idx);
         double c0 = iClose(Symbol(), tf, close_idx);
         strength = MathMin(1.0, w_now / (w_prev + 1e-12) - 1.0);
         if(w_now > w_prev * 1.15 && c0 > up0) { text = "布林收口后向上张开"; return 1; }
         if(w_now > w_prev * 1.15 && c0 < dn0) { text = "布林收口后向下张开"; return -1; }
        }
      else if(fid == V_KELTNER)
        {
         int per = (int)MathMax(5.0, p1);
         double mult = (p2 > 0) ? p2 : 2;
         double mid = iMA(Symbol(), tf, per, 0, MODE_EMA, PRICE_CLOSE, close_idx);
         double a = iATR(Symbol(), tf, per, close_idx);
         double c0 = iClose(Symbol(), tf, close_idx);
         strength = MathMin(1.0, MathAbs(c0 - mid) / (a + 1e-12) / mult);
         if(c0 > mid + mult * a) { text = StringFormat("突破肯特纳上轨(EMA%d±%.1fATR)", per, mult); return 1; }
         if(c0 < mid - mult * a) { text = StringFormat("跌破肯特纳下轨(EMA%d±%.1fATR)", per, mult); return -1; }
        }
     }
   //========== 族4 均值回归 ==========//
   else if(fam == FAM_REVERSION)
     {
      if(fid == R_BANDS_TOUCH)
        {
         int per = (int)MathMax(5.0, p1);
         double dev = (p2 > 0) ? p2 : 2;
         double up1 = iBands(Symbol(), tf, per, dev, MODE_SMA, PRICE_CLOSE, MODE_UPPER, close_idx + 1);
         double dn1 = iBands(Symbol(), tf, per, dev, MODE_SMA, PRICE_CLOSE, MODE_LOWER, close_idx + 1);
         double mid0 = iBands(Symbol(), tf, per, dev, MODE_SMA, PRICE_CLOSE, MODE_MAIN, close_idx);
         double c1 = iClose(Symbol(), tf, close_idx + 1);
         double c0 = iClose(Symbol(), tf, close_idx);
         strength = MathMin(1.0, MathAbs(mid0 - c0) / (atr * g_point + 1e-12));
         if(c1 < dn1 && c0 > dn1) { text = "触布林下轨反弹回归"; return 1; }                                        // 做空逻辑反向=买回
         if(c1 > up1 && c0 < up1) { text = "触布林上轨回落回归"; return -1; }
        }
      else if(fid == R_MA_DIST)
        {
         int per = (int)MathMax(5.0, p1);
         double mult = (p2 > 0) ? p2 : 2;
         double ma = iMA(Symbol(), tf, per, 0, MODE_SMA, PRICE_CLOSE, close_idx);
         double a = iATR(Symbol(), tf, per, close_idx);
         double c0 = iClose(Symbol(), tf, close_idx);
         double dist = (c0 - ma) / (a + 1e-12);
         strength = MathMin(1.0, MathAbs(dist) / (mult + 0.5));
         if(dist < -mult) { text = StringFormat("价低于MA%d达%.1fATR 回归多", per, MathAbs(dist)); return 1; }
         if(dist >  mult) { text = StringFormat("价高于MA%d达%.1fATR 回归空", per, dist); return -1; }
        }
      else if(fid == R_RSI_EXTREME)
        {
         int per = (int)MathMax(2.0, p1);
         double ex = (p2 > 0 && p2 < 50) ? p2 : 20;
         double r0 = iRSI(Symbol(), tf, per, PRICE_CLOSE, close_idx);
         strength = MathMin(1.0, (50 - r0) / 50.0 + 0.2);
         if(r0 < ex)        { text = StringFormat("RSI<%.0f 极端超卖回归多", ex); return 1; }
         if(r0 > 100 - ex)  { text = StringFormat("RSI>%.0f 极端超买回归空", 100 - ex); return -1; }
        }
     }
   //========== 族5 形态反转 ==========//
   else if(fam == FAM_PATTERN)
     {
      double body_mult = (p1 > 0) ? p1 : 2;                                                    // 影线/实体倍数
      double body_pct  = (p2 > 0) ? p2 / 100.0 : 0.25;                                         // 最大实体占比
      double o0 = iOpen(Symbol(), tf, close_idx),      c_0 = iClose(Symbol(), tf, close_idx);
      double h0 = iHigh(Symbol(), tf, close_idx),      l0 = iLow(Symbol(), tf, close_idx);
      double o1 = iOpen(Symbol(), tf, close_idx + 1),  c_1 = iClose(Symbol(), tf, close_idx + 1);
      double h1 = iHigh(Symbol(), tf, close_idx + 1),  l1 = iLow(Symbol(), tf, close_idx + 1);
      if(fid == P_ENGULF)
        {
         double bs0 = MathAbs(c_0 - o0), bs1 = MathAbs(c_1 - o1);                              // 实体
         strength = MathMin(1.0, bs0 / (atr * g_point + 1e-12));
         if(c_1 < o1 && c_0 > o0 && c_0 >= o1 && o0 <= c_1) { text = "看涨吞没形态"; return 1; }
         if(c_1 > o1 && c_0 < o0 && c_0 <= o1 && o0 >= c_1) { text = "看跌吞没形态"; return -1; }
        }
      else if(fid == P_PINBAR)
        {
         double range0 = h0 - l0, body0 = MathAbs(c_0 - o0);
         if(range0 < 1e-12) return 0;
         double up_shadow = h0 - MathMax(c_0, o0), dn_shadow = MathMin(c_0, o0) - l0;
         strength = MathMin(1.0, body_pct);
         if(body0 / range0 <= body_pct && dn_shadow >= body_mult * body0 && dn_shadow > up_shadow) { text = "锤子线(PinBar)看涨"; return 1; }
         if(body0 / range0 <= body_pct && up_shadow >= body_mult * body0 && up_shadow > dn_shadow)  { text = "流星线(PinBar)看跌"; return -1; }
        }
      else if(fid == P_FRACTAL)
        {
         double c0 = iClose(Symbol(), tf, close_idx);
         double hi_f = 0, lo_f = 0;
         for(int fk = close_idx + 1; fk <= close_idx + 40 && (hi_f == 0 || lo_f == 0); fk++)     // 向后找最近有效分型
           {
            if(hi_f == 0) { double v = iFractals(Symbol(), tf, MODE_UPPER, fk); if(v > 0) hi_f = v; } // 上分型=摆动高点
            if(lo_f == 0) { double v = iFractals(Symbol(), tf, MODE_LOWER, fk); if(v > 0) lo_f = v; } // 下分型=摆动低点
           }
         strength = 0.5;
         if(hi_f > 0 && c0 > hi_f) { text = "收盘突破最近上分型做多"; return 1; }
         if(lo_f > 0 && c0 < lo_f) { text = "收盘跌破最近下分型做空"; return -1; }
        }
     }
   //========== 族6 到价网格 ==========//
   else if(fam == FAM_LEVEL)
     {
      if(fid == L_PRICE)
        {
         double c1 = iClose(Symbol(), tf, close_idx + 1);                                   // 上一根收盘
         double c0 = iClose(Symbol(), tf, close_idx);                                        // 本根收盘
         if(p1 > 0 && c1 < p1 && c0 >= p1) { text = StringFormat("收盘价上破%.5f", p1); strength = 1; return 1; }
         if(p2 > 0 && c1 > p2 && c0 <= p2) { text = StringFormat("收盘价下破%.5f", p2); strength = 1; return -1; }
        }
      else if(fid == L_GRID)
        {
         double step = p1 * g_point;                                                           // 网格间距(点→价格)
         double base = (p2 > 0) ? p2 : iClose(Symbol(), tf, close_idx + 1);                    // 中枢价，0=用前一根收盘
         if(step <= 0) return 0;
         double c0 = iClose(Symbol(), tf, close_idx);
         double off = c0 - base;                                                               // 相对中枢偏移
         strength = 0.4;
         if(off >  step) { text = "较中枢上移超1格做多"; return 1; }
         if(off < -step) { text = "较中枢下移超1格做空"; return -1; }
        }
     }
   return 0;                                                                                   // 无信号
  }
//--- 历史某 K 线位置的方向（回测/预测投票用：返回 +1/-1/0，不取强度文本）---------------------
int 因子方向(int fam, int fid, double p1, double p2, int tf, int index)
  {
   double s; string t;
   return 因子信号(fam, fid, p1, p2, tf, index, 0, s, t);
  }
//=================== 因子投票 & 回测（多因子共振 + 历史验证）====================
//--- 因子近期投票：在最近 lookback 根已完成K上统计该方法发出的多空信号次数与净倾向 -----------
//--- 输出 up=做多信号数 dn=做空信号数；返回净倾向 = up-dn（正偏多，负偏空，0 均衡）
int 因子投票(int fam, int fid, double p1, double p2, int tf, int lookback, int &up, int &dn)
  {
   up = 0; dn = 0;
   if(tf <= 0) tf = Period();
   if(lookback < 2) lookback = 2;
   if(iBars(Symbol(), tf) < lookback + 3) return 0;
   for(int i = 1; i <= lookback; i++)                                                          // 从最近已完成K往回
     {
      int s = 因子方向(fam, fid, p1, p2, tf, i);
      if(s > 0) up++;
      else if(s < 0) dn++;
     }
   return up - dn;
  }
//--- 因子回测：对最近 lookback 根，按信号发出时的方向看未来 fwd 根的涨跌，统计胜率与累计点数 ---
//--- 只做多空的"信号→短期收益"一致性检验，是量化里最朴素的样本内验证（非完整盈亏回测）--------
//--- 输出 sigs=信号总数 win=方向正确数 net_pts=累计方向净点数(正=方法近期有效)
void 因子回测(int fam, int fid, double p1, double p2, int tf, int lookback, int fwd, int &sigs, int &win, double &net_pts)
  {
   sigs = 0; win = 0; net_pts = 0;
   if(tf <= 0) tf = Period();
   if(lookback < 2) lookback = 2;
   if(fwd < 1) fwd = 1;
   int need = lookback + fwd + 3;
   if(iBars(Symbol(), tf) < need) return;                                                     // 历史不足直接返回
   for(int i = fwd + 1; i <= lookback; i++)                                                   // i 处发信号，未来 fwd 根看结果
     {
      int s = 因子方向(fam, fid, p1, p2, tf, i);
      if(s == 0) continue;
      double p_in  = iClose(Symbol(), tf, i);                                                 // 信号K收盘价
      double p_out = iClose(Symbol(), tf, i - fwd);                                            // fwd 根后的收盘价
      double chg = (p_out - p_in) / g_point;                                                   // 点数变化(涨为正)
      sigs++;
      if(s * chg > 0) win++;                                                                    // 方向正确(多做涨/空做跌)
      net_pts = net_pts + s * chg;                                                              // 带方向累计点数
     }
  }
#endif
// 因子库结束标记。