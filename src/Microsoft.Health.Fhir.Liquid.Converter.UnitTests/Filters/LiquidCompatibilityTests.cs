// Copyright Service Well AB. Licensed under Apache-2.0.
using System;
using System.Collections.Generic;
using System.Globalization;
using DotLiquid;
using Xunit;

namespace Microsoft.Health.Fhir.Liquid.Converter.UnitTests.FilterTests
{
    // Characterize the existing syntax before changing either binding or semantics.
    // Replace these expectations only alongside an explicitly reviewed migration.
    public class LiquidCompatibilityTests
    {
        private static string Render(string expression)
        {
            var context = new Context(
                environments: new List<Hash> { new Hash() },
                outerScope: new Hash(),
                registers: new Hash(),
                errorsOutputMode: ErrorsOutputMode.Rethrow,
                maxIterations: 1000,
                formatProvider: CultureInfo.InvariantCulture,
                cancellationToken: default);
            context.AddFilters(typeof(Filters));
            context.AddFilters(typeof(FlcFilters));
            var parameters = RenderParameters.FromContext(context, CultureInfo.InvariantCulture);
            return Template.Parse(expression).Render(parameters);
        }

        [Theory]
        [InlineData("42", "42", "true")]
        [InlineData("'abc'", "abc", "false")]
        [InlineData("true", "true", "false")]
        [InlineData("false", "false", "false")]
        public void HistoricalNumericSpellingPassesInputThrough(string input, string original, string parses)
        {
            Assert.Equal("is_na_n", Template.NamingConvention.GetMemberName(nameof(Filters.IsNaN)));
            Assert.Equal(original, Render("{{ " + input + " | is_nan }}"));
            Assert.Equal(parses, Render("{{ " + input + " | is_na_n }}"));
        }

        [Theory]
        [InlineData("'CodeSystem/[p0]', 'demo'")]
        [InlineData("'CodeSystem/[p0]/[p1]', 'demo', 'two'")]
        public void PositionalStringsFailInDotLiquidBeforeSendingARequest(string arguments)
        {
            // An invalid absolute URI cannot contact a server even if binding changes.
            var exception = Assert.ThrowsAny<Exception>(() =>
                Render("{{ 'invalid-base' | fhir_terminology_client: " + arguments + " }}"));
            Assert.IsType<InvalidCastException>(exception.GetBaseException());
            Assert.Contains("System.Object[]", exception.GetBaseException().Message);
        }
    }
}
