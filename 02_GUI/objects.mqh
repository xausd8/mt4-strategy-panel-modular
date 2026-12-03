// StrategyPanel v1 对象库。职责：原生对象封装（矩形/文字/输入框）、对象注册表、批量拖动、前缀删除。
// 性能要点：控件坐标一律以「相对面板左上角」注册进 g_obj_names/g_rel_x/g_rel_y，
//           拖动时只改 XDISTANCE/YDISTANCE 不重建对象，一次 ChartRedraw 收口（PanelPerf 思路）。
// 修改入口：想加新的控件类型，照 Rect/Lbl/Edit 的样子再写一个，末尾记得调 注册对象()。
// 本文件只用 MT4 原生 ObjectCreate/ObjectSet*，不依赖任何外部库。
#ifndef SP_OBJECTS_MQH
#define SP_OBJECTS_MQH
string g_obj_names[MAX_OBJECTS];                  // 注册表：对象名
int    g_rel_x[MAX_OBJECTS];                      // 注册表：相对面板左上角 X
int    g_rel_y[MAX_OBJECTS];                      // 注册表：相对面板左上角 Y
int    g_obj_count = 0;                           // 注册表：已登记对象个数
//--- 登记对象坐标（重名时只更新相对坐标，不重复登记）---------------------------------------
void 注册对象(string name, int rx, int ry)
  {
   for(int i = 0; i < g_obj_count; i++)            // 扫描已登记表，找同名对象
     {
      if(g_obj_names[i] == name)
        {
         g_rel_x[i] = rx;                          // 命中则刷新相对坐标
         g_rel_y[i] = ry;
         return;
        }
     }
   if(g_obj_count >= MAX_OBJECTS) return;          // 超出容量直接忽略，避免数组越界
   g_obj_names[g_obj_count] = name;                // 记录对象名
   g_rel_x[g_obj_count]     = rx;                  // 记录相对 X
   g_rel_y[g_obj_count]     = ry;                  // 记录相对 Y
   g_obj_count++;                                  // 计数自增
  }
//--- 通用底色矩形-----------------------------------------------------------------
void Rect(string name, int rx, int ry, int w, int h, color bg, color border)
  {
   if(ObjectFind(0, name) < 0)                     // 不存在才创建，存在就复用属性
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER,      CORNER_LEFT_UPPER); // 以左上角为基准
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,   g_panel_x + rx);    // 绝对 X
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,   g_panel_y + ry);    // 绝对 Y
   ObjectSetInteger(0, name, OBJPROP_XSIZE,       w);                 // 宽
   ObjectSetInteger(0, name, OBJPROP_YSIZE,       h);                 // 高
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,     bg);                // 填充色
   ObjectSetInteger(0, name, OBJPROP_COLOR,       border);            // 边框色
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);       // 平面边框
   ObjectSetInteger(0, name, OBJPROP_WIDTH,       1);                 // 边框粗细
   ObjectSetInteger(0, name, OBJPROP_BACK,        false);             // 不置于 K 线之后
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE,  false);             // 禁止鼠标选中
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,      true);              // 不进对象列表，保持图表干净
   注册对象(name, rx, ry);                                            // 登记相对坐标供拖动批量移动
  }
//--- 文字标签（OBJ_LABEL 必须显式设文字，否则显示默认 "Label"）-----------------------------
void Lbl(string name, string text, int rx, int ry, color clr, int size = 0, string font = "Arial")
  {
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER); // 左上角基准
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,  g_panel_x + rx);    // 绝对 X
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,  g_panel_y + ry);    // 绝对 Y
   ObjectSetString(0,  name, OBJPROP_TEXT,       text);              // 关键：显式写文字，防 "Label"
   ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);               // 文字颜色
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   (size > 0) ? size : g_font_size); // 字号
   ObjectSetString(0,  name, OBJPROP_FONT,       font);              // Arial 系统字体直接支持中文
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);             // 禁止选中
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);              // 不进对象列表
   ObjectSetInteger(0, name, OBJPROP_BACK,       false);             // 不置于背景
   注册对象(name, rx, ry);                                            // 登记相对坐标
  }
//--- 字号（磅）按屏幕 DPI 换算成实际像素高度：MT4 的字体大小单位是磅，1 磅 = DPI/72 像素 ----------
int 文字像素高()
  {
   int h = (int)MathRound((double)g_font_size * (double)g_dpi / 72.0);
   if(h < 1) h = 1;
   return h;
  }
//--- 文字在高度 box_h 的框里垂直居中所需的顶部偏移（OBJ_LABEL 锚点是文字左上角）-------------------
int 垂直居中(int box_h)
  {
   int r = (box_h - 文字像素高()) / 2;
   if(r < 0) r = 0;
   return r;
  }
//--- 只读文本框（当按钮/单元格用，可点击但不接受键盘输入）---------------------------------------
void Cell(string name, string text, int rx, int ry, int w, int h, color clr, color bg, int align)
  {
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_EDIT, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER); // 左上角基准
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,  g_panel_x + rx);    // 绝对 X
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,  g_panel_y + ry);    // 绝对 Y
   ObjectSetInteger(0, name, OBJPROP_XSIZE,      w);                 // 宽
   ObjectSetInteger(0, name, OBJPROP_YSIZE,      h);                 // 高
   ObjectSetString(0,  name, OBJPROP_TEXT,       text);              // 显示内容
   ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);               // 文字色
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,    bg);                // 底色
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, CLR_GRID);        // 边框色
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   g_font_size);       // 字号
   ObjectSetString(0,  name, OBJPROP_FONT,       "Arial");           // 字体
   ObjectSetInteger(0, name, OBJPROP_ALIGN,      align);             // 对齐方式
   ObjectSetInteger(0, name, OBJPROP_READONLY,   true);              // 只读，点击不弹键盘
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);             // 禁止选中
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);              // 不进对象列表
   注册对象(name, rx, ry);                                            // 登记相对坐标
  }
//--- 批量移动全部已登记对象（拖动时唯一的重绘来源）---------------------------------------
void 移动所有对象(int nx, int ny)
  {
   for(int i = 0; i < g_obj_count; i++)
     {
      ObjectSetInteger(0, g_obj_names[i], OBJPROP_XDISTANCE, nx + g_rel_x[i]); // 新绝对 X
      ObjectSetInteger(0, g_obj_names[i], OBJPROP_YDISTANCE, ny + g_rel_y[i]); // 新绝对 Y
     }
   ChartRedraw();                                 // 坐标变了必须重绘，否则拖拽留残影
  }
//--- 判断某对象是否已登记（避免重复创建时反复写注册表）--------------------------------------
bool 已登记(string name)
  {
   for(int i = 0; i < g_obj_count; i++)
      if(g_obj_names[i] == name) return true;     // 命中返回真
   return false;                                  // 未登记
  }
//--- 取消登记（滚动条滑块等需要临时移出注册表的对象用）------------------------------------
void 取消登记(string name)
  {
   for(int i = 0; i < g_obj_count; i++)
     {
      if(g_obj_names[i] != name) continue;        // 只找同名对象
      for(int k = i; k < g_obj_count - 1; k++)    // 前移覆盖，保持数组紧凑
        {
         g_obj_names[k] = g_obj_names[k + 1];
         g_rel_x[k]     = g_rel_x[k + 1];
         g_rel_y[k]     = g_rel_y[k + 1];
        }
      g_obj_count--;                              // 数量减一
      return;
     }
  }
//--- 更新单个对象的相对坐标（滑块位置变化后同步，保证拖动后位置正确）------------------------
void 改相对坐标(string name, int rx, int ry)
  {
   for(int i = 0; i < g_obj_count; i++)
     {
      if(g_obj_names[i] != name) continue;
      g_rel_x[i] = rx;                            // 覆盖旧相对 X
      g_rel_y[i] = ry;                            // 覆盖旧相对 Y
      return;
     }
  }
//--- 改对象绝对坐标（滑块这类需要脱离面板坐标系的对象用）-----------------------------------
void 设绝对坐标(string name, int ax, int ay)
  {
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, ax); // 绝对 X
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, ay); // 绝对 Y
  }
//--- 设置文字（不重建对象，只换内容，滚动刷新走这条路径）----------------------------------
void 设文字(string name, string text)
  {
   ObjectSetString(0, name, OBJPROP_TEXT, text);  // 直接改 OBJPROP_TEXT
  }
//--- 设置底色与文字色（选中行高亮、按钮悬停用）-------------------------------------------
void 设颜色(string name, color bg, color fg)
  {
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);   // 底色（矩形/输入框有效）
   ObjectSetInteger(0, name, OBJPROP_COLOR,   fg);   // 文字或边框色
  }
//--- 显示或隐藏对象（收起面板时把内容区全部隐藏）------------------------------------------
void 设显示(string name, bool show)
  {
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, show ? OBJ_ALL_PERIODS : OBJ_NO_PERIODS); // 可见性
  }
//--- 按前缀批量删除对象（关面板、清空预测线都走这里）--------------------------------------
int 删前缀(string prefix)
  {
   return ObjectsDeleteAll(0, prefix);           // MT4 原生按前缀批删，返回删除个数
  }
//--- 按前缀批量设置显示状态-----------------------------------------------------------
void 前缀显示(string prefix, bool show)
  {
   int total = ObjectsTotal((long)0, -1, -1);           // 图表对象总数（显式 long 消除重载歧义）
   for(int i = 0; i < total; i++)
     {
      string nm = ObjectName(0, i);             // 逐个取对象名
      if(StringFind(nm, prefix) == 0) 设显示(nm, show); // 命中前缀则改可见性
     }
  }
//--- 清理注册表里对象已不存在的死条目（切页删除控件后必须调用）--------------------------------
void 清死登记()
  {
   for(int i = g_obj_count - 1; i >= 0; i--)              // 倒序删除，前移不影响未扫下标
     {
      if(ObjectFind(0, g_obj_names[i]) < 0)
        {
         for(int k = i; k < g_obj_count - 1; k++)
           {
            g_obj_names[k] = g_obj_names[k + 1];
            g_rel_x[k]     = g_rel_x[k + 1];
            g_rel_y[k]     = g_rel_y[k + 1];
           }
         g_obj_count--;
        }
     }
  }
//--- 命中测试：点 (px,py) 是否落在面板内 (rx,ry,w,h) 区域（px/py 已是面板相对坐标）------------
bool 命中区(int px, int py, int rx, int ry, int w, int h)
  {
   return (px >= rx && px < rx + w && py >= ry && py < ry + h);
  }
#endif
// 对象库结束标记。