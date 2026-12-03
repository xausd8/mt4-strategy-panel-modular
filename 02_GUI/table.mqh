// StrategyPanel v1 表格层。职责：通用表格控件（表头/数据行/滚动条/选中行）、弹出选择框、行内临时输入框。
// 性能核心：可视行对象一次建满（table_建表()），滚动与刷新只改 OBJPROP_TEXT，绝不重建对象；
//           200 行数据拖动也不卡，因为一次刷新只写 g_vis_rows × g_cols 个文字。
// 事件链路：OnChartEvent 鼠标 → table_鼠标按下() 命中单元格/滚动条/右键 → 写状态或调模块回调。
// 修改入口：加列改 table_设列()；改行高/底色改 config.mqh 的 BASE_ROW_H / CLR_ROW_*；模块只需填 g_cell[][] 文字。
#ifndef SP_TABLE_MQH
#define SP_TABLE_MQH
int    g_cols        = 0;                       // 当前页列数
int    g_col_w[MAX_COLS];                       // 每列实际宽度（像素）
string g_col_name[MAX_COLS];                    // 每列表头文字
int    g_col_align[MAX_COLS];                   // 每列对齐方式
int    g_rows_total  = 0;                       // 当前页数据总行数
int    g_vis_rows    = 10;                      // 当前页可视行数
int    g_scroll      = 0;                       // 滚动偏移（首行下标）
int    g_target_scroll = 0;                     // 节流目标滚动偏移
bool   g_scroll_pending = false;                // 滚动待 OnTimer 消费
int    g_sel_row     = -1;                      // 选中行（数据下标）
int    g_max_rows    = MAX_ROWS;                // 数据缓冲上限
string g_cell[MAX_VIS_ROWS][MAX_COLS];          // 可视区单元格文字缓冲
color  g_cell_clr[MAX_VIS_ROWS][MAX_COLS];      // 可视区单元格文字色缓冲
bool   g_sb_drag     = false;                   // 正在拖动滚动条滑块
int    g_sb_off      = 0;                       // 滑块抓取点偏移
int    g_thumb_h     = 20;                      // 滑块高度
int    g_thumb_y     = 0;                       // 滑块绝对 Y（相对面板顶部）
int    g_track_top   = 0;                       // 轨道顶部 Y
int    g_track_h     = 0;                       // 轨道高度
int    g_thumb_idx   = -1;                      // 滑块在注册表中的下标
string g_menu_cb     = "";                      // 弹出框回调标识（模块用）
int    g_menu_row    = -1;                      // 弹出框对应的数据行
int    g_menu_col    = -1;                      // 弹出框对应的列
int    g_menu_cnt    = 0;                       // 弹出框项数
string g_menu_item[MAX_MENU];                   // 弹出框项文字
int    g_menu_val[MAX_MENU];                    // 弹出框项数值
int    g_edit_row    = -1;                      // 行内编辑对应数据行
int    g_edit_col    = -1;                      // 行内编辑对应列
string g_edit_cb     = "";                      // 编辑回调标识
int    g_menu_x      = 0;                       // 弹出框相对面板 X
int    g_menu_y      = 0;                       // 弹出框相对面板 Y
int    g_menu_w      = 0;                       // 弹出框宽度
//--- 单元格对象名（行用可视行号，与数据行解耦，滚动时对象不变）------------------------------
//--- 注意：对象名不含页号。切页时先整体删除再重建，避免新旧页对象重叠残留。-----------------------
string cell名(int vis_r, int c)
  {
   return SP_PFX + "cell_r" + IntegerToString(vis_r) + "_c" + IntegerToString(c);
  }
//--- 行底色对象名 -------------------------------------------------------------------------
string rowbg名(int vis_r)
  {
   return SP_PFX + "rowbg_r" + IntegerToString(vis_r);
  }
//--- 表头对象名 ---------------------------------------------------------------------------
string head名(int c)
  {
   return SP_PFX + "head_c" + IntegerToString(c);
  }
//--- 设置当前页的列定义（模块切页时调用）-----------------------------------------------------
void table_设列(int cnt, string &names[], int &widths[], int &aligns[])
  {
   g_cols = cnt;
   if(g_cols > MAX_COLS) g_cols = MAX_COLS;
   int x = S(BASE_INSET);
   for(int i = 0; i < g_cols; i++)
     {
      g_col_name[i]   = names[i];                                        // 表头文字
      g_col_w[i]      = (widths[i] > 0) ? S(widths[i]) : g_btn_w;         // BASE 值 → 实际像素
      g_col_align[i]  = aligns[i];                                        // 对齐
      x = x + g_col_w[i];
     }
  }
//--- 计算可视行数（直接采用行数参数，面板高度已按它算好，保证四页行数一致）------------------------
void table_算可视行()
  {
   int n = g_rows_want;                                                  // 用户设定的显示行数
   if(n < 1) n = 1;                                                      // 至少 1 行，防 0 除
   if(n > MAX_VIS_ROWS) n = MAX_VIS_ROWS;                                // 不超过缓冲上限
   g_vis_rows = n;
   g_track_top = g_body_top;                                              // 轨道顶 = 数据区顶
   g_track_h   = g_vis_rows * g_row_h;                                    // 轨道高 = 可视区高
   if(g_rows_total > g_vis_rows && g_track_h > 0)
      g_thumb_h = (int)((double)g_track_h * g_vis_rows / g_rows_total + 0.5); // 滑块高度按占比
   else
      g_thumb_h = g_track_h;                                              // 无需滚动时滑块占满
   if(g_thumb_h < S(16)) g_thumb_h = S(16);                               // 太短抓不住
  }
//--- 建表头（只建一次，切页时按当前页列定义重建文字）--------------------------------------------
void table_建表头()
  {
   int x = S(BASE_INSET);
   Rect(SP_PFX + "head_bg", 0, g_head_top, g_panel_w, g_head_h, CLR_HEAD, CLR_GRID);          // 表头底色
   for(int i = 0; i < g_cols; i++)
     {
      string nm = head名(i);
      if(ObjectFind(0, nm) < 0)
         ObjectCreate(0, nm, OBJ_EDIT, 0, 0, 0);
      ObjectSetInteger(0, nm, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
      ObjectSetInteger(0, nm, OBJPROP_XDISTANCE,  g_panel_x + x);
      ObjectSetInteger(0, nm, OBJPROP_YDISTANCE,  g_panel_y + g_head_top + S(1));
      ObjectSetInteger(0, nm, OBJPROP_XSIZE,      g_col_w[i] - S(1));
      ObjectSetInteger(0, nm, OBJPROP_YSIZE,      g_head_h - S(2));
      ObjectSetString(0,  nm, OBJPROP_TEXT,       g_col_name[i]);         // 表头文字，防 "Label"
      ObjectSetInteger(0, nm, OBJPROP_COLOR,      CLR_TEXT_HI);
      ObjectSetInteger(0, nm, OBJPROP_BGCOLOR,    CLR_HEAD);
      ObjectSetInteger(0, nm, OBJPROP_BORDER_COLOR, CLR_GRID);
      ObjectSetInteger(0, nm, OBJPROP_FONTSIZE,   g_font_size);
      ObjectSetString(0,  nm, OBJPROP_FONT,         "Arial");              // Arial 系统字体直接支持中文
      ObjectSetInteger(0, nm, OBJPROP_ALIGN,      g_col_align[i]);
      ObjectSetInteger(0, nm, OBJPROP_READONLY,   true);
      ObjectSetInteger(0, nm, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, nm, OBJPROP_HIDDEN,     true);
      注册对象(nm, x, g_head_top + S(1));
      x = x + g_col_w[i];
     }
  }
//--- 建可视行对象（一次建满 g_vis_rows 行 × g_cols 列，滚动时只改文字）---------------------------
void table_建行()
  {
   for(int r = 0; r < g_vis_rows; r++)
     {
      int y = g_body_top + r * g_row_h;                                   // 行 Y
      Rect(rowbg名(r), 0, y, g_panel_w - g_scroll_w, g_row_h, (r % 2 == 0) ? CLR_ROW_A : CLR_ROW_B, CLR_GRID); // 斑马纹底色
      int x = S(BASE_INSET);
      for(int c = 0; c < g_cols; c++)
        {
         Cell(cell名(r, c), "", x, y + S(1), g_col_w[c] - S(1), g_row_h - S(2), CLR_TEXT, CLR_PANEL_BG, g_col_align[c]); // 空文字占位
         x = x + g_col_w[c];
        }
     }
  }
//--- 建滚动条（轨道 + 滑块）-------------------------------------------------------------
void table_建滚动条()
  {
   int sx = g_panel_w - g_scroll_w;
   Rect(SP_PFX + "sb_track", sx, g_track_top, g_scroll_w, g_track_h, CLR_TAB_BG, CLR_GRID);     // 轨道
   Rect(SP_PFX + "sb_thumb", sx + S(1), g_track_top, g_scroll_w - S(2), g_thumb_h, CLR_BTN, CLR_GRID); // 滑块初始放轨道顶
   取消登记(SP_PFX + "sb_thumb");                                                          // 滑块坐标独立于面板，移出注册表
  }
//--- 计算滑块位置并绘制（滚动比例映射）------------------------------------------------------
void table_画滑块()
  {
   int max_scroll = g_rows_total - g_vis_rows;
   if(max_scroll < 1) max_scroll = 1;                                                      // 防 0 除
   double ratio = (double)g_scroll / max_scroll;                                            // 滚动比例
   int track = g_track_h - g_thumb_h;
   if(track < 0) track = 0;
   g_thumb_y = g_track_top + (int)(ratio * track + 0.5);                                    // 滑块相对面板 Y
   int sx = g_panel_w - g_scroll_w;
   ObjectSetInteger(0, SP_PFX + "sb_thumb", OBJPROP_XSIZE, g_scroll_w - S(2));
   ObjectSetInteger(0, SP_PFX + "sb_thumb", OBJPROP_YSIZE, g_thumb_h);
   设绝对坐标(SP_PFX + "sb_thumb", g_panel_x + sx + S(1), g_panel_y + g_thumb_y);            // 绝对坐标
   改相对坐标(SP_PFX + "sb_thumb", sx + S(1), g_thumb_y);                                    // 面板拖动时同步
   if(!已登记(SP_PFX + "sb_thumb")) 注册对象(SP_PFX + "sb_thumb", sx + S(1), g_thumb_y);      // 参与批量移动
  }
//--- 把数据填进可视区缓冲（模块提供取值回调，本层不关心业务）------------------------------------
void table_填缓冲(string val, color clr, int vis_r, int c)
  {
   if(vis_r < 0 || vis_r >= MAX_VIS_ROWS) return;                                           // 越界防护：行下标
   if(c < 0 || c >= MAX_COLS) return;                                                       // 越界防护：列下标，防 array out of range 崩溃
   g_cell[vis_r][c]     = val;                                                              // 文字
   g_cell_clr[vis_r][c] = clr;                                                              // 颜色
  }
//--- 只更新可视行文字（性能核心：不重建对象，滚动 N 行也只写 vis×cols 个文字）-----------------------
void table_刷新()
  {
   if(g_minimized || g_panel_closed) return;                                                // 收起时不浪费
   table_算可视行();
   for(int r = 0; r < g_vis_rows; r++)
     {
      int drow = g_scroll + r;                                                             // 对应数据行
      string rb = rowbg名(r);
      color bg = (g_sel_row == drow) ? CLR_ROW_SEL : (((r % 2 == 0) ? CLR_ROW_A : CLR_ROW_B)); // 选中高亮
      ObjectSetInteger(0, rb, OBJPROP_BGCOLOR, bg);                                        // 行底色
      for(int cb = 0; cb < g_cols; cb++) ObjectSetInteger(0, cell名(r, cb), OBJPROP_BGCOLOR, bg); // 底色透给单元格，选中高亮才可见
      for(int c = 0; c < g_cols; c++)
        {
         string nm = cell名(r, c);
         if(drow < g_rows_total)
           {
            设文字(nm, g_cell[r][c]);                                                      // 写文字
            ObjectSetInteger(0, nm, OBJPROP_COLOR, g_cell_clr[r][c]);                       // 写颜色
           }
         else
           {
            设文字(nm, "");                                                                 // 超出部分清空
           }
        }
     }
   table_画滑块();
  }
//--- 切页：先删旧表控件，再按新页列定义重建，最后由模块填数据-------------------------------------
void table_换页(int page)
  {
   g_scroll = 0;
   g_target_scroll = 0;
   g_scroll_pending = false;
   g_sel_row = -1;
   g_rows_total = 0;
   删前缀(SP_MENU_PREFIX);                                       // 切页先关弹出框，防残留吞点击
   g_menu_cnt = 0;
   删前缀(SP_EDIT_PREFIX);                                       // 丢弃未保存的行内输入框
   g_edit_row = -1;
   删前缀(SP_PFX + "cell");                                     // 删旧页全部单元格
   删前缀(SP_PFX + "rowbg");                                    // 删旧页全部行底色
   删前缀(SP_PFX + "head");                                     // 删旧表头
   删前缀(SP_PFX + "sb");                                       // 删旧滚动条
   清死登记();                                                   // 注册表同步剔除已删对象
   删前缀(SP_FCAST_PREFIX);                                          // 离开该页时清掉图上的预测画线
   删前缀(SP_PFX + "bar");                                           // 清掉幅度分布柱体
   删前缀(SP_PFX + "lbl");                                           // 清掉柱体标签
   g_fcast_line = -1;                                                // 画线脏标记复位
   g_fcast_sig = -1;                                                 // 柱状图指纹复位
   if(page == TAB_MAIN)          mod_主菜单_装载列();
   else if(page == TAB_POSITION) mod_持仓_装载列();
   else if(page == TAB_HISTORY)  mod_平仓_装载列();
   else if(page == TAB_PLAN)     mod_策略_装载列();
   else                          mod_预测_装载列();
   table_算可视行();
   table_建表头();
   table_建行();
   table_建滚动条();
   if(page == TAB_MAIN)          mod_主菜单_刷新();
   else if(page == TAB_POSITION) mod_持仓_刷新();
   else if(page == TAB_HISTORY)  mod_平仓_刷新();
   else if(page == TAB_PLAN)     mod_策略_刷新();
   else                          mod_预测_刷新();
  }
//--- 数据行发生变化后由模块调用（重算滚动并刷新）---------------------------------------------
void table_数据变化()
  {
   if(g_scroll > g_rows_total - 1) g_scroll = g_rows_total - 1;                             // 越界回退
   if(g_scroll < 0) g_scroll = 0;
   table_算可视行();
   table_刷新();
   ChartRedraw();
  }
//--- 弹出选择框：在 (px,py) 附近显示一项列表，选择后回调模块--------------------------------------
void table_弹选择(string cb, int drow, int col, int px, int py, string &items[], int &vals[], int cnt)
  {
   删前缀(SP_MENU_PREFIX);                                                                  // 先关旧的
   g_menu_cb = cb;
   g_menu_row = drow;
   g_menu_col = col;
   g_menu_cnt = cnt;
   if(g_menu_cnt > MAX_MENU) g_menu_cnt = MAX_MENU;
   for(int i = 0; i < g_menu_cnt; i++)
     {
      g_menu_item[i] = items[i];
      g_menu_val[i]  = vals[i];
     }
   g_menu_w = S(120);
   int mh = g_menu_cnt * g_row_h + S(4);
   int mx = px;
   int my = py;
   if(mx + g_menu_w > g_panel_w) mx = g_panel_w - g_menu_w;                                  // 右边界钳制
   if(my + mh > g_panel_h) my = g_panel_h - mh;                                              // 下边界钳制
   if(my < 0) my = 0;
   g_menu_x = mx;                                                                            // 记录供命中判定
   g_menu_y = my;
   Rect(SP_MENU_PREFIX + "_bg", mx, my, g_menu_w, mh, CLR_MENU_BG, CLR_GRID);                  // 框底
   for(int k = 0; k < g_menu_cnt; k++)
     {
      string iname = SP_MENU_PREFIX + "_i" + IntegerToString(k);                              // 用 Rect 作项，避免 STATE 复位问题
      Rect(iname, mx + S(2), my + S(2) + k * g_row_h, g_menu_w - S(4), g_row_h, CLR_MENU_BG, CLR_MENU_BG);
      Lbl(iname + "_t", g_menu_item[k], mx + S(6), my + S(2) + k * g_row_h + 垂直居中(g_row_h), CLR_TEXT);
     }
   ChartRedraw();
  }
//--- 关闭弹出框 -------------------------------------------------------------------------
void table_关弹框()
  {
   if(g_menu_cnt > 0)
     {
      删前缀(SP_MENU_PREFIX);                                                                    // 删除全部弹框控件
      清死登记();                                                                                // 同步剔除注册表死条目
      g_menu_cnt = 0;
      ChartRedraw();
     }
  }
//--- 行内编辑：在单元格位置建临时 OBJ_EDIT，回车保存后销毁（保持图表对象极少）---------------------
void table_行内编辑(string cb, int drow, int col, string init)
  {
   删前缀(SP_EDIT_PREFIX);
   g_edit_cb = cb;
   g_edit_row = drow;
   g_edit_col = col;
   int vis_r = drow - g_scroll;
   if(vis_r < 0 || vis_r >= g_vis_rows) return;                                            // 不在可视区不弹
   int x = S(BASE_INSET);
   for(int c = 0; c < col && c < g_cols; c++) x = x + g_col_w[c];                            // 定位列 X
   int y = g_body_top + vis_r * g_row_h;
   string nm = SP_EDIT_PREFIX + "_e";
   if(ObjectFind(0, nm) < 0) ObjectCreate(0, nm, OBJ_EDIT, 0, 0, 0);
   ObjectSetInteger(0, nm, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
   ObjectSetInteger(0, nm, OBJPROP_XDISTANCE,    g_panel_x + x);
   ObjectSetInteger(0, nm, OBJPROP_YDISTANCE,    g_panel_y + y);
   ObjectSetInteger(0, nm, OBJPROP_XSIZE,        g_col_w[col] - S(1));
   ObjectSetInteger(0, nm, OBJPROP_YSIZE,        g_row_h);
   ObjectSetInteger(0, nm, OBJPROP_FONTSIZE,     g_font_size);
   ObjectSetString(0,  nm, OBJPROP_FONT,         "Arial");
   ObjectSetString(0,  nm, OBJPROP_TEXT,         init);                                     // 初值
   ObjectSetInteger(0, nm, OBJPROP_COLOR,        CLR_WHITE);
   ObjectSetInteger(0, nm, OBJPROP_BGCOLOR,      CLR_BG_EDIT);
   ObjectSetInteger(0, nm, OBJPROP_BORDER_COLOR, CLR_TEXT_HI);
   ObjectSetInteger(0, nm, OBJPROP_READONLY,     false);                                    // 可输入
   ObjectSetInteger(0, nm, OBJPROP_ALIGN,        ALIGN_LEFT);
   ObjectSetInteger(0, nm, OBJPROP_SELECTABLE,   true);                                       // 可选中：用户再点一下即可聚焦输入
   ObjectSetInteger(0, nm, OBJPROP_HIDDEN,       false);                                      // 需聚焦，不进隐藏列表
   ObjectSetInteger(0, nm, OBJPROP_ZORDER,       10);                                         // 抬高 Z 层，压在只读单元格之上
   ChartRedraw();
  }
//--- 表格区鼠标按下（px,py 相对面板；right 是否右键）。返回 true 表示已消费--------------------
bool table_鼠标按下(int px, int py, bool right)
  {
   if(g_minimized || g_panel_closed) return false;                                           // 收起或关闭时表格不可点
   if(g_menu_cnt > 0)                                                                        // 弹出框打开中
     {
      for(int i = 0; i < g_menu_cnt; i++)
        {
         int item_y = g_menu_y + S(2) + i * g_row_h;                                          // 该项顶部 Y
         if(px >= g_menu_x && px < g_menu_x + g_menu_w && py >= item_y && py < item_y + g_row_h)
           {
            选择事件(g_menu_cb, g_menu_row, g_menu_col, g_menu_val[i]);                        // 回调模块
            table_关弹框();
            return true;
           }
        }
      table_关弹框();                                                                         // 点框外关闭
      return true;
     }
   if(px >= g_panel_w - g_scroll_w && py >= g_track_top && py < g_track_top + g_track_h)      // 滚动条轨道
     {
      if(py >= g_thumb_y && py < g_thumb_y + g_thumb_h)
        {
         g_sb_drag = true;
         g_sb_off = py - g_thumb_y;
        }
      else
        {
         int jump = (py - g_track_top - g_thumb_h / 2);                                       // 点轨道跳转
         if(jump < 0) jump = 0;
         int track = g_track_h - g_thumb_h;
         if(track < 1) track = 1;
         double r = (double)jump / track;
         int maxs = g_rows_total - g_vis_rows;
         if(maxs < 0) maxs = 0;
         g_scroll = (int)(r * maxs + 0.5);
         table_刷新();
         ChartRedraw();
        }
      return true;
     }
   if(py >= g_body_top && py < g_body_top + g_vis_rows * g_row_h)                             // 数据区
     {
      int vis_r = (py - g_body_top) / g_row_h;
      int drow = g_scroll + vis_r;
      g_row_clicked = vis_r;
      if(drow >= g_rows_total) { g_sel_row = -1; table_刷新(); ChartRedraw(); return true; }
      int x = S(BASE_INSET);
      g_col_clicked = -1;
      for(int c = 0; c < g_cols; c++)
        {
         if(px >= x && px < x + g_col_w[c]) { g_col_clicked = c; break; }
         x = x + g_col_w[c];
        }
      g_sel_row = drow;                                                                       // 选中该数据行
      table_刷新();
      ChartRedraw();
      单元格事件(g_tab, drow, g_col_clicked, right);                                           // 回调模块（右键快捷平仓等）
      return true;
     }
   return false;
  }
//--- 滚动条拖动更新（只写目标，OnTimer 消费）---------------------------------------------
void table_滚动拖动(int py)
  {
   int ny = py - g_sb_off;                                                                    // 滑块新 Y
   int track = g_track_h - g_thumb_h;
   if(track < 1) track = 1;
   if(ny < g_track_top) ny = g_track_top;
   if(ny > g_track_top + track) ny = g_track_top + track;
   double r = (double)(ny - g_track_top) / track;
   int maxs = g_rows_total - g_vis_rows;
   if(maxs < 0) maxs = 0;
   int ns = (int)(r * maxs + 0.5);
   if(ns != g_target_scroll)
     {
      g_target_scroll = ns;
      g_scroll_pending = true;                                                                // 交给 OnTimer
     }
  }
//--- 滚轮不可用时的翻页：由滑块与分页按钮负责，本层不再保留滚轮函数（已删除死代码）------------
//--- 行内编辑回车收口：读取文字、删除临时输入框、回调模块---------------------------------------
void table_输入完成(string text)
  {
   删前缀(SP_EDIT_PREFIX);                                                                        // 用完即删，保持图表对象极少
   if(g_edit_row < 0) return;
   string cb = g_edit_cb;
   int rw = g_edit_row;
   int cl = g_edit_col;
   g_edit_row = -1;
   g_edit_cb = "";
   编辑完成(cb, rw, cl, text);
  }
#endif
// 表格层结束标记。