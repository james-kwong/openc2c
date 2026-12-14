using Silk.NET.Maths;
using System;

namespace exterioropenc2c
{
    public static class VectorHelpers
    {
        public static Vector2D<int> RoundedToInt(this Vector2D<double> vector)
        {
            return vector
                .Rounded()
                .As<int>();
        }

        public static Vector2D<double> Rounded(this Vector2D<double> vector)
        {
            return new Vector2D<double>(
                Math.Round(vector.X),
                Math.Round(vector.Y)
            );
        }
    }
}
