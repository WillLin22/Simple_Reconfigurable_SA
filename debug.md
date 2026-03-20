ERROR:

Warning:
3. DIM参数在很多地方还在用数字8而不是参数

Pass:
1. localbuffer传输数据与数据转置无问题，pe的local接收无问题
2. pe的接收对轴无问题，下面pe正确将result传给上面pe，上面pe正确做了乘加操作
3. sharebuffer传输时延4周期无问题，当前并未实现全流水无问题

TODO:
resultout按照0-7排列和按照7-0排列会不会对面积等有很大影响？应该不会吧


ERROR:
1. Result_buffer需要对应改，该工作还没做
2. k_mode在result没传完前关闭导致接线错误

Warning:
share buffer:fifo没写满时停逻辑

Pass:
1. localbuffer在单k_mode功能无误
