// StrategyPanel v1 事件分发层。职责：把面板层与表格层的回调（按钮/单元格/弹框选择/行内编辑完成）派发到各模块。
// 链路：OnChartEvent → 本层函数 → mod_xx_按钮() / mod_xx_单元格() / 策略_应用选择() 等。
// 修改入口：新增按钮只改 OCE_建按钮表()；新增弹框回调类型在 选择事件() 加一个分支；新增可编辑列在 编辑完成() 加分支。
// 按钮表用「页号_i序号」定位，与 panel_画工具栏() 的对象命名完全一致。
#ifndef SP_OCE_MQH
#define SP_OCE_MQH
//--- 建立各页工具栏按钮（主菜单页 1 个；模块页首按钮固定「主菜单」用于返回，派发层拦截）----------
void OCE_建按钮表()
  {
   string pm[1]; int wm[1];
   pm[0]="刷新状态"; wm[0]=62;                                                                   // 0 刷新主菜单统计
   panel_建按钮(TAB_MAIN, pm, wm, 1);
   string p0[8]; int w0[8];
   p0[0]="主菜单"; w0[0]=50; p0[1]="刷新";   w0[1]=44; p0[2]="开多";   w0[2]=44; p0[3]="开空";   w0[3]=44;
   p0[4]="平选中"; w0[4]=56; p0[5]="一键全平"; w0[5]=62; p0[6]="脱管选中"; w0[6]=62; p0[7]="保存"; w0[7]=44;
   panel_建按钮(TAB_POSITION, p0, w0, 8);
   string p1[5]; int w1[5];
   p1[0]="主菜单"; w1[0]=50; p1[1]="刷新";   w1[1]=44; p1[2]="导出CSV";  w1[2]=62;
   p1[3]="清理备注"; w1[3]=62; p1[4]="放宽上限"; w1[4]=62;
   panel_建按钮(TAB_HISTORY, p1, w1, 5);
   string p2[10]; int w2[10];
   p2[0]="主菜单"; w2[0]=50; p2[1]="新增";   w2[1]=44; p2[2]="删除";   w2[2]=44; p2[3]="复制";   w2[3]=44;
   p2[4]="启停";   w2[4]=44; p2[5]="全停";   w2[5]=44; p2[6]="全启";   w2[6]=44; p2[7]="扫描";   w2[7]=44; p2[8]="保存"; w2[8]=44;
   p2[9]="回测本策略"; w2[9]=72;
   panel_建按钮(TAB_PLAN, p2, w2, 10);
   string p3[7]; int w3[7];
   p3[0]="主菜单"; w3[0]=50; p3[1]="重算";   w3[1]=44; p3[2]="按预测开仓"; w3[2]=68; p3[3]="加长"; w3[3]=44;
   p3[4]="缩短";   w3[4]=44; p3[5]="显示线"; w3[5]=52; p3[6]="清画线"; w3[6]=52;
   panel_建按钮(TAB_PREDICT, p3, w3, 7);
  }
//--- 按钮点击派发：模块页第 0 个按钮固定返回主菜单，其余把索引减 1 交给模块处理-------------------
void 按钮事件(int page, int idx)
  {
   if(page == TAB_MAIN) { mod_主菜单_按钮(idx); if(page != TAB_PREDICT) { table_刷新(); ChartRedraw(); } return; }
   if(idx == 0) { panel_切页(TAB_MAIN); return; }                                                // 次菜单返回一级
   int sub = idx - 1;                                                                            // 模块内部索引从 0 基
   if(page == TAB_POSITION)      mod_持仓_按钮(sub);
   else if(page == TAB_HISTORY)  mod_平仓_按钮(sub);
   else if(page == TAB_PLAN)     mod_策略_按钮(sub);
   else                          mod_预测_按钮(sub);
   if(page != TAB_PREDICT) { table_刷新(); ChartRedraw(); }                                      // 预测页自己会重画
  }
//--- 表格单元格点击派发（drow 数据行下标，col 列号，right 是否右键）-----------------------------
void 单元格事件(int page, int drow, int col, bool right)
  {
   if(col < 0) return;                                                                          // 空白区不处理
   if(page == TAB_MAIN)          mod_主菜单_单元格(drow, col, right);
   else if(page == TAB_POSITION) mod_持仓_单元格(drow, col, right);
   else if(page == TAB_HISTORY)  mod_平仓_单元格(drow, col, right);
   else if(page == TAB_PLAN)     mod_策略_单元格(drow, col, right);
   else                          mod_预测_单元格(drow, col, right);
   ChartRedraw();
  }
//--- 弹出选择框确认派发（cb 回调标识，row 数据行，val 选项值）---------------------------------
void 选择事件(string cb, int row, int col, int val)
  {
   if(cb == "exit")     { 持仓_应用平仓策略(row, val); return; }                                 // 持仓单换平仓策略（左键点「平仓策略」列）
   if(cb == "sltp")     { 持仓_设止损档位(row, val);   return; }                                 // 止损止盈档位（左键点「止损止盈」列）
   if(cb == "fam" || cb == "fid" || cb == "tf" || cb == "dir" || cb == "sexit" || cb == "lots" || cb == "sltp2")
     {
      if(cb == "sltp2") cb = "sltp";                                                             // 统一走策略止损止盈分支
      策略_应用选择(cb, row, val);
      return;
     }
   提示("未识别的选择回调：" + cb);
  }
//--- 行内编辑完成派发（text 为用户输入内容）---------------------------------------------------
void 编辑完成(string cb, int drow, int col, string text)
  {
   if(cb == "memo")
     {
      if(g_tab == TAB_POSITION)
        {
         if(drow >= 0 && drow < g_rows_total) { 设单备注(g_pos_ticket[drow], text); 提示(StringFormat("持仓单 %d 备注已保存", g_pos_ticket[drow])); }
        }
      else
        {
         if(drow >= 0 && drow < g_rows_total) { 设单备注(g_his_ticket[drow], text); 提示(StringFormat("历史单 %d 备注已保存", g_his_ticket[drow])); }
        }
      mod_当前页刷新();
      return;
     }
   if(cb == "strname")
     {
      if(drow >= 0 && drow < g_strat_cnt)
        {
         g_strat[drow].name = (StringLen(text) > 0) ? text : g_strat[drow].name;
         写策略文件();
         提示(StringFormat("策略 %d 名称已改为 %s", drow + 1, g_strat[drow].name));
        }
      mod_当前页刷新();
      return;
     }
   if(cb == "strreason")
     {
      if(drow >= 0 && drow < g_strat_cnt)
        {
         g_strat[drow].reason = text;                                                            // 开单原因理由
         写策略文件();
         提示("开单原因已保存，将随下次开仓写入订单备注");
        }
      mod_当前页刷新();
      return;
     }
   if(cb == "strp")
     {
      if(drow >= 0 && drow < g_strat_cnt)
        {
         double v = StringToDouble(text);
         if(v <= 0) { 提示("输入无效，未修改"); return; }
         if(col == 4) g_strat[drow].p1 = v;
         if(col == 5) g_strat[drow].p2 = v;
         写策略文件();
         提示(StringFormat("%s 参数%d 已设为 %s", g_strat[drow].name, col - 3, DoubleToString(v, g_digits)));
        }
      mod_当前页刷新();
      return;
     }
   提示("未识别的编辑回调：" + cb);
  }
//--- 刷新当前页（各页统一入口，避免调用者判页）-----------------------------------------------
void mod_当前页刷新()
  {
   if(g_tab == TAB_MAIN)          mod_主菜单_刷新();
   else if(g_tab == TAB_POSITION) mod_持仓_刷新();
   else if(g_tab == TAB_HISTORY)  mod_平仓_刷新();
   else if(g_tab == TAB_PLAN)     mod_策略_刷新();
   else                            mod_预测_刷新();
   ChartRedraw();
  }
//--- 主 OnChartEvent：鼠标移动、对象点击、输入完成三条路径--------------------------------------
void OCE_主(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_OBJECT_ENDEDIT)                                                           // 行内编辑回车
     {
      if(StringFind(sparam, SP_EDIT_PREFIX) == 0)
        {
         string txt = ObjectGetString(0, sparam, OBJPROP_TEXT);
         table_输入完成(txt);
         ChartRedraw();
        }
      return;
     }
   if(id == CHARTEVENT_OBJECT_CLICK)                                                             // 控件点击（备用路径）
     {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);                                          // 统一复位，防二次点击失效
      return;
     }
   if(id == CHARTEVENT_MOUSE_MOVE)                                                                 // 只由鼠标事件驱动，避免重复触发
     {
      OCE_鼠标(lparam, dparam, sparam);
      return;
     }
  }
//--- 鼠标按下/移动/松开主处理（面板坐标与命中判定）------------------------------------------
void OCE_鼠标(const long &lparam, const double &dparam, const string &sparam)
  {
   int mx = (int)lparam;
   int my = (int)dparam;
   g_cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   g_ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
   if(mx < 0 || my < 0)                                                                           // 指针移出图表
     {
      OCE_松开();
      return;
     }
   int btn = (int)StringToInteger(sparam);                                                        // 按键位掩码
   g_mouse_btn = btn;
   bool left  = ((btn & 1) != 0);                                                                  // 左键
   bool right = ((btn & 2) != 0);                                                                 // 右键
   int px = mx - g_panel_x;
   int py = my - g_panel_y;
   int cur_h = g_minimized ? g_title_h : g_panel_h;                                                // 收起后只剩标题栏高度
   bool inside = (px >= 0 && px < g_panel_w && py >= 0 && py < cur_h);
   if(g_sb_drag && left)
     {
      table_滚动拖动(py);                                                                          // 拖动滑块，只写目标
      return;
     }
   if(g_dragging && left)
     {
      panel_拖动更新(mx, my);
      return;
     }
   if(left && !g_mouse_down)
     {
      g_mouse_down = true;
      if(inside)
        {
         ChartSetInteger(0, CHART_MOUSE_SCROLL, false);                                            // 面板内禁止图表拖动
         if(!panel_鼠标按下(px, py, false))
            if(!table_鼠标按下(px, py, false))
               if(py < g_title_h && !g_panel_closed) panel_拖动(px, py, mx, my);                   // 标题空白区拖动
        }
      else
         table_关弹框();                                                                           // 点面板外关掉弹出框
     }
   else if(right && !g_mouse_down)
     {
      g_mouse_down = true;
      if(inside && !g_minimized && !g_panel_closed)
        {
         if(!table_鼠标按下(px, py, true)) 提示("右键表格行可快捷平仓");
        }
     }
   else if(!left && !right && g_mouse_down)
      OCE_松开();
  }
//--- 松开处理：把待处理位移/滚动立即落地，恢复图表拖动----------------------------------------
void OCE_松开()
  {
   if(!g_mouse_down && !g_dragging && !g_sb_drag) return;
   g_mouse_down = false;
   if(g_move_pending)
     {
      g_move_pending = false;
      g_panel_x = g_target_x;
      g_panel_y = g_target_y;
      移动所有对象(g_panel_x, g_panel_y);
     }
   if(g_scroll_pending)
     {
      g_scroll_pending = false;
      g_scroll = g_target_scroll;
      table_刷新();
     }
   g_dragging = false;
   g_sb_drag = false;
   ChartSetInteger(0, CHART_MOUSE_SCROLL, g_chart_scroll_orig);
   ChartRedraw();
  }
//--- 单击兜底函数已删除：CHARTEVENT_CLICK 与 MOUSE_MOVE 会对同一次点击重复派发，只保留鼠标事件驱动。
//--- OnTimer：30 毫秒节流消费鼠标写入的目标状态（面板不卡 CPU 的关键）--------------------------
void OCE_定时器()
  {
   if(g_move_pending)
     {
      g_move_pending = false;
      if(g_target_x != g_panel_x || g_target_y != g_panel_y)
        {
         g_panel_x = g_target_x;
         g_panel_y = g_target_y;
         移动所有对象(g_panel_x, g_panel_y);
        }
     }
   if(g_scroll_pending)
     {
      g_scroll_pending = false;
      if(g_target_scroll != g_scroll)
        {
         g_scroll = g_target_scroll;
         table_刷新();
         ChartRedraw();
        }
     }
   if(g_mouse_btn == 0 && g_dragging) g_dragging = false;                                         // 按键状态丢失兜底
  }
#endif
// 事件分发层结束标记。