// Copyright Service Well AB. Licensed under Apache-2.0.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;

namespace Microsoft.Health.Fhir.Liquid.Converter
{
    // DotLiquid selects overloads by arity. It does not collect positional values
    // into the params array on the public .NET API.
    internal static class LiquidBindings
    {
        public static IDictionary<string, object> FhirTerminologyClient(string server, string request)
        {
            if (request?.Contains("[p0]", StringComparison.Ordinal) == true || request?.Contains("[p1]", StringComparison.Ordinal) == true)
            {
                throw new ArgumentException("Missing terminology substitution value.");
            }

            return FlcFilters.FhirTerminologyClient(server, request);
        }

        public static IDictionary<string, object> FhirTerminologyClient(string server, string request, object value) =>
            Send(server, request, Value(value));

        public static IDictionary<string, object> FhirTerminologyClient(string server, string request, object first, object second) =>
            Send(server, request, Value(first), Value(second));

        // IsNaN on the public Filters type is the historical is_na_n parser.
        // This distinct spelling exposes is_nan without changing that .NET contract.
        public static bool IsNan(object value) =>
            !double.TryParse(Convert.ToString(value, CultureInfo.InvariantCulture), NumberStyles.Float,
                CultureInfo.InvariantCulture, out double number) || !double.IsFinite(number);

        private static IDictionary<string, object> Send(string server, string request, params string[] values)
        {
            if (string.IsNullOrWhiteSpace(request) || request.Any(char.IsWhiteSpace) || request.Any(char.IsControl) ||
                request.StartsWith('/') || request.Contains('\\') || request.Contains('#'))
            {
                throw new ArgumentException("Expected a relative terminology request.");
            }

            for (int i = 0; i < values.Length; i++)
            {
                string token = $"[p{i}]";
                if (!request.Contains(token, StringComparison.Ordinal))
                {
                    throw new ArgumentException("Missing terminology placeholder.");
                }

                request = request.Replace(token, values[i], StringComparison.Ordinal);
            }

            if (request.Contains("[p", StringComparison.Ordinal) || !Uri.TryCreate(request, UriKind.Relative, out _) ||
                request.Split('?')[0].Split('/').Any(part => Uri.UnescapeDataString(part) is "." or ".."))
            {
                throw new ArgumentException("Invalid relative terminology request or unresolved placeholder.");
            }

            // Keep the existing FHIR client, response conversion and error propagation.
            return FlcFilters.FhirTerminologyClient(server, request);
        }

        private static string Value(object value)
        {
            string text = value switch
            {
                string s => s,
                int or long or decimal or double => Convert.ToString(value, CultureInfo.InvariantCulture),
                _ => null,
            };

            // Accept a single pre-encoded component. Never decode it into URL delimiters.
            if (string.IsNullOrEmpty(text))
            {
                throw new ArgumentException("Expected a nonempty terminology value.");
            }

            for (int i = 0; i < text.Length; i++)
            {
                char c = text[i];
                if (char.IsAsciiLetterOrDigit(c) || c is '-' or '_' or '.' or '~')
                {
                    continue;
                }

                if (c != '%' || i + 2 >= text.Length || !Uri.IsHexDigit(text[i + 1]) || !Uri.IsHexDigit(text[i + 2]))
                {
                    throw new ArgumentException("Expected a URL-encoded terminology value.");
                }

                i += 2;
            }

            return text;
        }
    }
}
