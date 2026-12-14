#pragma once

#include <chrono>
#include <thread>
#include <type_traits> // std::is_same_v
#include <ratio> // std::nano

namespace microlib {
	using TimerTick = void(*)();
	using TimerClock = std::chrono::high_resolution_clock;

	template <class Waiter>
	class Timer final {
	public:
		// It's guaranteed that Timer<T>::Tick will always be TimerTick
		using Tick = TimerTick;

		// It's guaranteed that Timer<T>::Clock will always be TimerClock
		using Clock = TimerClock;

		// For performance reasons,
		// although these static_assert's are most likely useless.

		static_assert(std::is_same_v<Clock::rep, long long>);
		static_assert(std::is_same_v<Clock::period, std::nano>);
		static_assert(std::is_same_v<Clock::duration, std::chrono::nanoseconds>);
		static_assert(Clock::is_steady);

		static_assert(std::is_same_v<Clock::duration::rep, Clock::rep>);
		static_assert(std::is_same_v<Clock::duration::period, Clock::period>);

		static_assert(std::is_same_v<Clock::time_point::clock, Clock>);
		static_assert(std::is_same_v<Clock::time_point::duration, Clock::duration>);
		static_assert(std::is_same_v<Clock::time_point::rep, Clock::rep>);
		static_assert(std::is_same_v<Clock::time_point::period, Clock::period>);

		// wait_until methods should take in the time_point by value, so we want it to be a WORD or less (8 bytes exactly for now)
		static_assert(sizeof(Clock::time_point) == 8);

		// We don't want the interval's type's size to be too big.
		// <= 8 is fine, just == 8 for now.
		static_assert(sizeof(std::chrono::nanoseconds) == 8);

	public:
		// Constructs a Timer with the specified interval in nanoseconds and an event handler.
		Timer(const std::chrono::nanoseconds interval, const Tick tick) : m_Interval(interval), m_Tick(tick) { }

		// Destructs the Timer. The Timer must be in a stopped state. This function is not thread safe **at all**.
		~Timer() { }

		// Delete copy constructor & assignment
		Timer(const Timer&) = delete;
		Timer& operator=(const Timer&) = delete;

		// Delete move constructor & assignment
		Timer(Timer&&) = delete;
		Timer& operator=(Timer&&) = delete;

	public:
		// You may not call start() on an already started timer. Must be called on the same thread as stop().
		void start() {
			m_Waiter.reset();

			m_Thread = std::thread(&Timer::threadStart, this);
		}

		// Stops the Timer. After this method returns, it's guaranteed that the installed tick event handler will not be called again until another call to start(). 
		// You may not call stop() on an already stopped timer. Must be called on the same thread as start().
		void stop() {
			m_Waiter.cancel();

			// block until it's guaranteed that no more m_Tick events will fire
			m_Thread.join();
		}

	private:
		const std::chrono::nanoseconds m_Interval;
		const Tick m_Tick;

		std::thread m_Thread;
		Waiter m_Waiter;

	private:
		void threadStart() {
			// Cache the interval for performance.
			const std::chrono::nanoseconds interval = m_Interval;

			Clock::time_point nextTickTime = Clock::now() + interval;

			// All Waiter::wait_until methods have to check for cancellation in some way or another; even a non-Cancellable WaitLoop
			// must check the cancel flag at least once in its wait_until method

			// If wait_until returns true, then we should continue. Else, cancelled.
			while (m_Waiter.wait_until(nextTickTime)) {
				m_Tick();

				// I tested adding interval to the time since the start of the call to m_Tick().
				// However, results were much worse than doing this, corroborated by this link:
				// https://stackoverflow.com/a/34661516
				nextTickTime += interval;

				// Uncomment the below lines if we don't want to make up the Timer's tick's due to m_Tick() taking
				// more than interval time
				//const Clock::time_point currentTime = Clock::now();
				//if (currentTime > nextTickTime) {
				//	nextTickTime = currentTime;
				//}
			}
		}
	};
}