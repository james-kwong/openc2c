#pragma once

#include <condition_variable>
#include <mutex>
#include <chrono>

#include "Timer.h"

namespace microlib {
	// We don't inline functions defined in the header of this class:
	// https://stackoverflow.com/questions/9734175/why-are-class-member-functions-inlined
	// Basically, free functions in headers are not inline by default, but member functions **defined** in a header are automatically inline
	// Hover with VS over the function to see the inline decorator

	// Waits using a condition variable. Highly power efficient.
	class ConditionVariableWaiter {
	public:
		ConditionVariableWaiter() : m_Cancel(false) { }
		~ConditionVariableWaiter() { }

		// Delete copy constructor & assignment
		ConditionVariableWaiter(const ConditionVariableWaiter&) = delete;
		ConditionVariableWaiter& operator=(const ConditionVariableWaiter&) = delete;

		// Delete move constructor & assignment
		ConditionVariableWaiter(ConditionVariableWaiter&&) = delete;
		ConditionVariableWaiter& operator=(ConditionVariableWaiter&&) = delete;

	public:
		// This function has all the requirements of Timer::start()
		void reset() {
			m_Cancel = false;
		}

		// This function has all the requirements of Timer::stop()
		void cancel() {
			{
				std::unique_lock<std::mutex> lock(m_Mutex);
				m_Cancel = true;
			}

			// It's safe to notify after unlocking
			m_CondVar.notify_one();
		}

		// No forceinline because the cost of a function call will be negligible compared to
		// locking a mutex & using the condition variable
		bool wait_until(const TimerClock::time_point timeout_time) {
			std::unique_lock<std::mutex> lock(m_Mutex);
			return !m_CondVar.wait_until(lock, timeout_time, [this] { return m_Cancel; });
		}

	private:
		std::condition_variable m_CondVar;
		std::mutex m_Mutex;

		bool m_Cancel;
	};
}