#include <curses.h>
#include "curspriv.h"

/* Winsch() inserts character 'c' at the cursor position in
   window 'win'. The cursor is advanced.
*/

int winsch(WINDOW *win, char c)
{
  int *temp1;
  int *temp2;
  int *end;
  int x = win->_curx;
  int y = win->_cury;
  int maxx = win->_maxx;
  int two = (c < ' ' || c == 0x7f);

  if ((c < ' ') && (c == '\n' || c == '\r' || c == '\t' || c == '\b'))
	return(waddch(win, c));
  /* refuse before shifting if waddch cannot fit the cell(s) here */
  if (!win->_scroll && y == win->_regbottom &&
      x > maxx - (two ? 2 : 1))
	return(ERR);
  end = &win->_line[y][x];
  temp1 = &win->_line[y][maxx];
  temp2 = temp1 - 1;
  if (two)			/* make space for 2 */
	temp2--;
  /* with two cells the last copy comes from x, not x-1 */
  while (temp1 > (two ? end + 1 : end)) *temp1-- = *temp2--;
  win->_maxchng[y] = maxx;
  if ((win->_minchng[y] == _NO_CHANGE) || (win->_minchng[y] > x))
	win->_minchng[y] = x;
  return(waddch(win, c));	/* fixes CTRL-chars too */
}				/* winsch */
