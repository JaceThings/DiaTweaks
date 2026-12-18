#import "StdPatch/StdPatch.h"

extern DPPatch DPAutoUnloadTabs, DPAutoUnloadOnLowMemory;

BOOL DPMemoryIsLow(void);
void DPAutoUnloadScan(void);
