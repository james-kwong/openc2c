#pragma once

//#include "LoopWaiter.h"
#include "ConditionVariableWaiter.h"
//#include "AutoWaiter.h"

//#include "WaitLoop.h"
//#include "CancellableWaitLoop.h"

//#include "NoOp.h"
//#include "PauseOp.h"
//#include "YieldOp.h"
//#include "SleepZeroOp.h"

#include "Timer.h"

namespace microlib {
	// Lowest energy-usage Timer
	using MinEnergyTimer = Timer<ConditionVariableWaiter>;

	// Highest precision Timer
	//using MaxPrecisionTimer = Timer<LoopWaiter<WaitLoop<NoOp>>>;

	// Median energy-usage and precision Timer
	//using MedianEnergyPrecisionTimer = Timer<AutoWaiter>;
}
