using System.Windows.Input;

namespace exterioropenc2c
{
    public interface ICommand<T> : ICommand
    {
        public bool CanExecute(T parameter);
        public void Execute(T parameter);
    }
}
