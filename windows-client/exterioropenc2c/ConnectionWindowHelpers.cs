using Silk.NET.Maths;

namespace exterioropenc2c
{
    public static class ConnectionWindowHelpers
    {
        /// <summary>
        /// Returns the position where <paramref name="size"/> is centered in <paramref name="containerSize"/>.
        /// Important: The unit of <paramref name="size"/> and <paramref name="containerSize"/> must be the same.
        /// </summary>
        public static Vector2D<double> GetCenteredSizePosition(Vector2D<double> size, Vector2D<double> containerSize)
        {
            return new(
                x: (containerSize.X / 2.0) - (size.X / 2.0),
                y: (containerSize.Y / 2.0) - (size.Y / 2.0)
            );
        }

        /// <summary>
        /// Calculates the maximum size of a rectangle that would fit destinationSize while also maintaining the same aspect ratio as sourceSize.
        /// </summary>
        /// <param name="destinationSize">The size of the rectangle that we're trying to adjust, in unit X.</param>
        /// <param name="sourceSize">The size of the source rectangle which contains the aspect ratio that we will maintain, in unit Y.</param>
        /// <returns>The adjusted size of <paramref name="destinationSize"/> that fits the aspect ratio of <paramref name="sourceSize"/>, in unit X.</returns>
        public static Vector2D<double> GetRatioCorrectedSize(Vector2D<double> destinationSize, Vector2D<double> sourceSize)
        {
            // Bigger AR's indicate more Width : Height ratio

            Vector2D<double> result;

            double guestAR = sourceSize.X / sourceSize.Y;
            double hostAR = destinationSize.X / destinationSize.Y;

            if (guestAR < hostAR)
            {
                // Guest is taller respectively than us (host)

                result = new(
                    x: guestAR * destinationSize.Y,
                    y: destinationSize.Y
                );
            }
            else if (guestAR > hostAR)
            {
                // Guest is wider respectively than us (host)

                result = new(
                    x: destinationSize.X,
                    y: destinationSize.X / guestAR
                );
            }
            else
            {
                result = destinationSize;
            }

            return result;
        }
    }
}
