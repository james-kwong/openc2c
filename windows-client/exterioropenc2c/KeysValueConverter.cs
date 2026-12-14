using System;
using System.Globalization;
using System.Windows;
using System.Windows.Data;

using Keys = System.Windows.Forms.Keys;
using KeysConverter = System.Windows.Forms.KeysConverter;

namespace exterioropenc2c
{
    [ValueConversion(typeof(Keys), typeof(String))]
    public class KeysValueConverter : IValueConverter
    {
        private readonly KeysConverter _converter;

        public KeysValueConverter()
        {
            _converter = new KeysConverter();
        }

        public object Convert(object value, Type targetType, object parameter, CultureInfo culture)
        {
            try
            {
                Keys keys = (Keys)value;

                return _converter.ConvertToInvariantString(keys) ?? DependencyProperty.UnsetValue;
            }
            catch
            {
                return DependencyProperty.UnsetValue;
            }
        }

        public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture)
        {
            try
            {
                if (value is string str)
                {
                    if (_converter.ConvertFromInvariantString(str) is Keys keys)
                    {
                        return keys;
                    }
                }

                return DependencyProperty.UnsetValue;
            }
            catch
            {
                return DependencyProperty.UnsetValue;
            }
        }
    }
}
