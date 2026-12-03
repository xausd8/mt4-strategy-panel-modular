// StrategyPanel v1 面板框架层。职责：标题栏(拖动/收起/关闭)、页签栏、每页工具栏按钮、底部状态栏。
// 事件链路：OnChartEvent 鼠标事件 → panel_鼠标() 判定命中标题栏/页签/按钮 → 只写目标状态 → OnTimer 消费。
// 修改入口：加页签改 config.mqh 的 TAB_COUNT 与 g_tab_name；改按钮文字/数量改 panel_建按钮()；改配色改 CLR_ 宏。
// 布局自上而下：标题栏 g_title_h → 页签栏 g_tab_h → 工具栏 g_tool_h → 表头 g_head_h → 数据行 → 状态栏 g_status_h。
#ifndef SP_PANEL_MQH
#define SP_PANEL_MQH
//--- 框架对象命名规则 -------------------------------------------------------------
#define SP_PFX       SP_OBJ_PREFIX               // 简写：面板对象前缀
#define SP_TITLE_BG  SP_PFX + "title_bg"         // 标题栏底色
#define SP_TITLE_TX  SP_PFX + "title_tx"         // 标题栏文字
#define SP_MIN_BTN   SP_PFX + "title_min"        // 收起/展开按钮
#define SP_CLOSE_BTN SP_PFX + "title_close"      // 关闭按钮（隐藏面板，不卸载 EA）
#define SP_TAB_BG0   SP_PFX + "tab_bg"           // 页签控件前缀（后接页号，框字一体，无独立文字对象）
#define SP_TOOL_BG   SP_PFX + "tool_bg"          // 工具栏底色
#define SP_BTN0      SP_PFX + "btn_p"            // 按钮前缀（后接 页号_i列号）
#define SP_STATUS_BG SP_PFX + "status_bg"        // 状态栏底色
#define SP_STATUS_TX SP_PFX + "status_tx"        // 状态栏文字
#define SP_PANEL_BG  SP_PFX + "panel_bg"         // 面板整体底色
int    g_tab_top     = 0;                       // 页签栏起始 Y（OnInit 计算）
int    g_tool_top    = 0;                       // 工具栏起始 Y
int    g_head_top    = 0;                       // 表头起始 Y
int    g_body_top    = 0;                       // 数据区起始 Y
int    g_status_top  = 0;                       // 状态栏起始 Y
int    g_btn_count[TAB_COUNT];                  // 每页按钮个数
string g_btn_label[TAB_COUNT][MAX_BTN];         // 每页按钮文字
int    g_btn_width[TAB_COUNT][MAX_BTN];         // 每页按钮宽度（相对像素）
bool   g_panel_closed = false;                  // 面板是否被用户关闭（关闭后只留标题栏）
//--- 原「数据区高度()」已删除：可视行数不再由面板高度整除反推，改由输入参数 UserVisibleRows 直接给定，
//--- 面板总高度反过来按行数算出（见主文件 OnInit），该函数已无任何调用者。
//--- 画标题栏（含拖动区、收起按钮、关闭按钮。符号用框字一体控件，不再用矩形+标签拼接）------------
void panel_画标题()
  {
   Rect(SP_TITLE_BG, 0, 0, g_panel_w, g_title_h, CLR_TITLE, CLR_TITLE_LN);                 // 标题栏底色
   Lbl(SP_TITLE_TX, "MT4 可视化策略面板 v1", S(BASE_INSET) + S(4), 垂直居中(g_title_h), CLR_WHITE); // 标题文字，按实际字高居中
   Cell(SP_MIN_BTN, g_minimized ? "+" : "-", g_panel_w - g_close_w * 2, 0, g_close_w, g_title_h, CLR_TEXT, CLR_TAB_OFF, ALIGN_CENTER);   // 收起按钮
   Cell(SP_CLOSE_BTN, "X", g_panel_w - g_close_w, 0, g_close_w, g_title_h, CLR_WHITE, CLR_CLOSE, ALIGN_CENTER);                            // 关闭按钮
  }
//--- 画页签栏（页签用框字一体的只读控件，MT4 原生垂直+水平居中，消除框字错位）-------------------
void panel_画页签()
  {
   Rect(SP_PFX + "tab_bg", 0, g_tab_top, g_panel_w, g_tab_h, CLR_TAB_BG, CLR_GRID);          // 页签栏通底
   int tw = g_panel_w / TAB_COUNT;                                                           // 单页宽度
   for(int t = 0; t < TAB_COUNT; t++)
     {
      string bn = SP_TAB_BG0 + IntegerToString(t);                                          // 页签控件名
      color bg = (t == g_tab) ? CLR_TAB_ON : CLR_TAB_OFF;                                     // 选中高亮
      color fg = (t == g_tab) ? CLR_WHITE : CLR_TEXT;                                          // 选中白字
      Cell(bn, g_tab_name[t], t * tw + S(1), g_tab_top, tw - S(2), g_tab_h, fg, bg, ALIGN_CENTER); // 框字一体
     }
  }
//--- 注册某页的工具栏按钮（labels/widths 为调用方的局部一维数组）------------------------------
void panel_建按钮(int page, string &labels[], int &widths[], int cnt)
  {
   if(page < 0 || page >= TAB_COUNT) return;                                                     // 越界保护
   int n = cnt;
   if(n > MAX_BTN) n = MAX_BTN;                                                                  // 超容量截断
   g_btn_count[page] = n;
   for(int i = 0; i < n; i++)
     {
      g_btn_label[page][i] = labels[i];                                                          // 记录文字
      g_btn_width[page][i] = (widths[i] > 0) ? S(widths[i]) : g_btn_w;                            // BASE 值换算成实际像素
     }
  }
//--- 画某页工具栏（关键：先删【所有页】的按钮对象再画当前页。按钮名含页号，
//--- 若只删当前页多余槽位，上一页的按钮会残留在同一行上，多页文字叠成一团）--------------------
void panel_画工具栏(int page)
  {
   for(int p = 0; p < TAB_COUNT; p++)                                                           // 遍历每一页
     for(int d = 0; d < MAX_BTN; d++)                                                           // 遍历按钮槽位
       {
        string old = SP_BTN0 + IntegerToString(p) + "_i" + IntegerToString(d);
        if(ObjectFind(0, old) > -1) ObjectDelete(0, old);                                        // 删按钮（框字一体的只读控件）
       }
   清死登记();                                                                                   // 注册表同步剔除已删对象
   Rect(SP_TOOL_BG, 0, g_tool_top, g_panel_w, g_tool_h, CLR_TOOL_BG, CLR_GRID);                 // 工具栏底色
   int x = S(4);                                                                                // 当前按钮横坐标
   for(int i = 0; i < g_btn_count[page]; i++)
     {
      int w = g_btn_width[page][i];
      string bn = SP_BTN0 + IntegerToString(page) + "_i" + IntegerToString(i);                  // 按钮对象名
      Cell(bn, g_btn_label[page][i], x, g_tool_top + S(2), w, g_tool_h - S(4), CLR_TEXT, CLR_BTN, ALIGN_CENTER); // 框字一体的只读控件，MT4 原生垂直+水平居中，彻底消除错位
      x = x + w + S(4);                                                                          // 下一个按钮右移
     }
  }
//--- 画底部状态栏 ------------------------------------------------------------------
void panel_画状态栏()
  {
   Rect(SP_STATUS_BG, 0, g_status_top, g_panel_w, g_status_h, CLR_TAB_BG, CLR_GRID);           // 底色
   int hh = 垂直居中(g_status_h);                                                    // 垂直居中
   Lbl(SP_STATUS_TX, g_status, S(6), g_status_top + hh, CLR_INFO_TXT_DEF());                    // 状态文字
  }
//--- 状态栏默认文字色（单独函数便于以后调色）--------------------------------------------
color CLR_INFO_TXT_DEF()
  {
   return CLR_TEXT_DIM;                                                                        // 弱化色，不抢表格视线
  }
//--- 设置状态栏提示 -----------------------------------------------------------------
void 提示(string msg)
  {
   g_status = msg;                                                                            // 记录文本
   if(ObjectFind(0, SP_STATUS_TX) > -1) 设文字(SP_STATUS_TX, g_status);                        // 已建则直接改文字
  }
//--- 画整个面板外框（底色 + 右边框），在所有模块画完之后调用一次即可---------------------------
void panel_画底板()
  {
   Rect(SP_PANEL_BG, 0, 0, g_panel_w, g_panel_h, CLR_PANEL_BG, CLR_GRID);                      // 通底，被上层覆盖
  }
//--- 重绘当前页的静态框架（标题/页签/工具栏/状态栏）---------------------------------------
void panel_刷新框架()
  {
   panel_画标题();                                                                             // 标题栏
   panel_画页签();                                                                             // 页签栏
   panel_画工具栏(g_tab);                                                                      // 当前页按钮
   panel_画状态栏();                                                                           // 状态栏
   ChartRedraw();                                                                              // 收口重绘
  }
//--- 各层起始 Y（标题 → 页签 → 工具栏 → 表头 → 数据 → 状态栏），原在主文件，移入面板层 -------------
void 计算布局()
  {
   g_tab_top    = g_title_h;                                                                    // 页签紧贴标题
   g_tool_top   = g_tab_top + g_tab_h;                                                          // 工具栏
   g_head_top   = g_tool_top + g_tool_h;                                                        // 表头
   g_body_top   = g_head_top + g_head_h;                                                        // 数据区
   g_status_top = g_panel_h - g_status_h;                                                       // 状态栏贴底
  }
//--- 按当前页与行数重算面板总高度（条形图区只有预测页需要，其他页不预留，避免底部出现空白带）------
//--- 同时做屏幕兜底：行数过多导致面板高出图表可视区时，自动收敛行数，保证状态栏可见。
void panel_高度重算()
  {
   g_bars_h = (g_tab == TAB_PREDICT) ? S(BASE_BARS_H) : 0;                                     // 条形图预留高度
   int fixed_h = S(BASE_FIXED_H) + g_bars_h;
   if(g_row_h > 0 && g_ch > 0)                                                                  // 图表高度已知才收敛
     {
      int max_rows = (g_ch - g_panel_y - S(16)) / g_row_h;                                      // 当前可视区还能放几行
      if(max_rows >= 1 && max_rows < g_rows_want) g_rows_want = max_rows;
     }
   if(g_rows_want < 1) g_rows_want = 1;
   if(g_rows_want > MAX_VIS_ROWS) g_rows_want = MAX_VIS_ROWS;
   g_panel_h = fixed_h + g_rows_want * g_row_h;                                                 // 固定区 + 条形图区 + 行数×行高
   计算布局();                                                                                  // 状态栏贴底，位置随总高变化
  }
//--- 切换页签：改颜色 + 重画工具栏 + 通知表格层换页----------------------------------------
void panel_切页(int new_tab)
  {
   if(new_tab < 0 || new_tab >= TAB_COUNT) return;                                             // 越界忽略
   if(new_tab == g_tab) return;                                                                // 同页不处理
   g_tab = new_tab;                                                                            // 记录当前页
   panel_高度重算();                                                                           // 先按新页重算总高，再画
   panel_画底板();
   panel_画页签();                                                                             // 刷新选中态
   panel_画工具栏(g_tab);                                                                      // 换按钮（内部会先删所有页的旧按钮）
   table_换页(g_tab);                                                                          // 表格层换数据
   ChartRedraw();
  }
//--- 收起/展开：只留标题栏，内容区整体隐藏----------------------------------------------
void panel_切换收起()
  {
   g_minimized = !g_minimized;                                                                 // 翻转状态
   bool show = !g_minimized;
   int hide_h = g_title_h;                                                                     // 收起后的面板高度
   if(g_minimized)
     {
      Rect(SP_PANEL_BG, 0, 0, g_panel_w, hide_h, CLR_PANEL_BG, CLR_GRID);                       // 底板压扁
      前缀显示(SP_TAB_BG0, false); 前缀显示(SP_TOOL_BG, false);
      前缀显示(SP_BTN0, false);     前缀显示(SP_PFX + "cell", false); 前缀显示(SP_PFX + "head", false);
      前缀显示(SP_PFX + "rowbg", false); 前缀显示(SP_STATUS_BG, false); 前缀显示(SP_STATUS_TX, false);
      前缀显示(SP_PFX + "sb", false);     前缀显示(SP_PFX + "lbl", false);
     }
   else
     {
      Rect(SP_PANEL_BG, 0, 0, g_panel_w, g_panel_h, CLR_PANEL_BG, CLR_GRID);                    // 底板恢复
      前缀显示(SP_TAB_BG0, true); 前缀显示(SP_TOOL_BG, true);
      前缀显示(SP_BTN0, true);    前缀显示(SP_PFX + "cell", true); 前缀显示(SP_PFX + "head", true);
      前缀显示(SP_PFX + "rowbg", true); 前缀显示(SP_STATUS_BG, true); 前缀显示(SP_STATUS_TX, true);
      前缀显示(SP_PFX + "sb", true);     前缀显示(SP_PFX + "lbl", true);
      table_换页(g_tab);                                                                        // 重新填充数据
      table_刷新();
     }
   panel_画标题();                                                                             // 刷新 +/- 符号
   ChartRedraw();
  }
//--- 关闭面板：隐藏全部面板对象，再点标题区可唤回------------------------------------------
void panel_关闭()
  {
   g_panel_closed = true;                                                                      // 标记已关闭
   前缀显示(SP_PFX, false);                                                                    // 全部隐藏
   删前缀(SP_MENU_PREFIX);                                                                     // 顺带关掉弹出框
   删前缀(SP_EDIT_PREFIX);                                                                     // 关掉未保存的输入框
   删前缀(SP_FCAST_PREFIX);                                                                    // 画线前缀不同步隐藏，这里直接删除
   g_fcast_line = -1;                                                                          // 画线脏标记复位
   Rect(SP_PFX + "reopen", 0, 0, S(90), g_title_h, CLR_TITLE, CLR_TITLE_LN);                    // 留一个唤回条
   Lbl(SP_PFX + "reopen_t", "唤回面板", S(6), 垂直居中(g_title_h), CLR_WHITE);
   ChartRedraw();
  }
//--- 唤回面板（关闭是把控件隐藏，这里必须先恢复可见性再刷新内容）------------------------------
void panel_唤回()
  {
   g_panel_closed = false;
   g_minimized = false;                                                                          // 唤回后按完整尺寸展开
   删前缀(SP_PFX + "reopen");                                                                     // 删掉唤回条本身
   前缀显示(SP_PFX, true);                                                                        // 关键：恢复可见性，否则重建成一片空白
   panel_画底板();
   panel_刷新框架();
   table_换页(g_tab);
   移动所有对象(g_panel_x, g_panel_y);                                                            // 用相对坐标重算绝对位置
   ChartRedraw();
  }
//--- 标题栏/页签/按钮的鼠标按下命中处理（返回 true 表示已消费本次点击）-----------------------
bool panel_鼠标按下(int px, int py, bool right)
  {
   if(g_panel_closed)                                                                          // 已关闭：只认唤回条
     {
      if(命中区(px, py, 0, 0, S(90), g_title_h)) { panel_唤回(); return true; }
      return false;
     }
   if(right) return false;                                                                     // 右键交给表格层做快捷平仓
   if(命中区(px, py, g_panel_w - g_close_w, 0, g_close_w, g_title_h)) { panel_关闭(); return true; }   // 关闭
   if(命中区(px, py, g_panel_w - g_close_w * 2, 0, g_close_w, g_title_h)) { panel_切换收起(); return true; } // 收起
   if(命中区(px, py, 0, 0, g_panel_w - g_close_w * 2, g_title_h)) return false;                // 标题空白区 → 走拖动
   if(py >= g_tab_top && py < g_tab_top + g_tab_h)                                             // 页签栏
     {
      int tw = g_panel_w / TAB_COUNT;
      int clicked = px / tw;
      if(clicked >= 0 && clicked < TAB_COUNT) { panel_切页(clicked); return true; }
      return false;
     }
   if(py >= g_tool_top && py < g_tool_top + g_tool_h)                                          // 工具栏按钮
     {
      int x = S(4);
      for(int i = 0; i < g_btn_count[g_tab]; i++)
        {
         int w = g_btn_width[g_tab][i];
         if(命中区(px, py, x, g_tool_top + S(2), w, g_tool_h - S(4)))
           {
            按钮事件(g_tab, i);                                                                // 交给模块层分发
            return true;
           }
         x = x + w + S(4);
        }
     }
   return false;
  }
//--- 拖动标题栏（px/py 为面板相对坐标，mx/my 为图表绝对坐标）------------------------------
void panel_拖动(int px, int py, int mx, int my)
  {
   if(g_panel_closed) return;
   g_dragging = true;                                                                          // 进入拖动态
   g_drag_off_x = px;                                                                          // 记录抓取点
   g_drag_off_y = py;
  }
//--- 计算拖动目标位置（越界钳制，只写 g_target_*，由 OnTimer 消费）-------------------------
void panel_拖动更新(int mx, int my)
  {
   int nx = mx - g_drag_off_x;                                                                 // 目标 X
   int ny = my - g_drag_off_y;                                                                 // 目标 Y
   int keep = S(40);                                                                           // 至少露出的像素，防止拖丢
   if(nx < -g_panel_w + keep) nx = -g_panel_w + keep;
   if(ny < 0) ny = 0;
   if(nx > g_cw - keep)       nx = g_cw - keep;
   int limit_h = g_minimized ? g_title_h : g_panel_h;                                          // 收起后只按标题栏算
   if(ny > g_ch - limit_h + keep) ny = g_ch - limit_h + keep;
   if(nx != g_target_x || ny != g_target_y)
     {
      g_target_x = nx;                                                                         // 只写目标状态，不重绘
      g_target_y = ny;
      g_move_pending = true;
     }
  }
#endif
// 面板框架层结束标记。