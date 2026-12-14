using System;
using System.Diagnostics;
using System.Threading;
using System.Threading.Tasks;

namespace exterioropenc2c
{
    public class FPSMeasuredEventArgs: EventArgs
    {
        public double FPS { get; }

        public FPSMeasuredEventArgs(double fps)
        {
            FPS = fps;
        }
    }

    public class FrameCounter: IDisposable
    {
        private readonly CancellationTokenSource _cancellationTokenSource;
        private readonly Task _task;

        private ulong _counter;
        private long _previousTimestamp;

        public event EventHandler<FPSMeasuredEventArgs>? FPSMeasured;

        public FrameCounter()
        {
            _cancellationTokenSource = new CancellationTokenSource();

            _task = new Task(async () =>
            {
                await TaskProc();
            }, _cancellationTokenSource.Token, TaskCreationOptions.LongRunning);

            _counter = 0;
            _previousTimestamp = 0;
        }

        public void Start()
        {
            _task.Start();
        }

        /// <summary>
        /// After this method returns, it's guaranteed that FPSMeasured will not be invoked again.
        /// </summary>
        public void Stop()
        {
            _cancellationTokenSource.Cancel();

            _task.Wait();
        }

        public void AddFrame()
        {
            Interlocked.Increment(ref _counter);
        }

        /// <summary>
        /// Must only be called after Stop() has been called.
        /// </summary>
        public void Dispose()
        {
            _cancellationTokenSource.Dispose();
        }

        private async Task TaskProc()
        {
            try
            {
                while (!_cancellationTokenSource.IsCancellationRequested)
                {
                    await Task.Delay(1000, _cancellationTokenSource.Token);

                    // At currentTimestamp in time, there were counter frames
                    ulong counter = Interlocked.Read(ref _counter);
                    long currentTimestamp = Stopwatch.GetTimestamp();

                    // Immediately reset _counter so there's a greater likelyhood ProcessedFrame() calls will remain for the next iteration
                    Interlocked.Exchange(ref _counter, 0);

                    TimeSpan delta = Stopwatch.GetElapsedTime(_previousTimestamp, currentTimestamp);

                    double fps = ((double)counter) / delta.TotalSeconds;
                    FPSMeasured?.Invoke(this, new FPSMeasuredEventArgs(fps));

                    // Ensures any ProcessedFrame()'s calls are accounted for next loop, and the time these few LOC's don't skew the measurement
                    _previousTimestamp = currentTimestamp;
                }
            }
            catch (OperationCanceledException)
            {
                // Ignore...
            }
        }
    }
}
