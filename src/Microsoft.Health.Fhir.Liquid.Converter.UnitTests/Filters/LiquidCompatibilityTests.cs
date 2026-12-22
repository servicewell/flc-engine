// Copyright Service Well AB. Licensed under Apache-2.0.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using DotLiquid;
using Microsoft.Health.Fhir.Liquid.Converter.Models;
using Microsoft.Health.Fhir.Liquid.Converter.Processors;
using Xunit;

namespace Microsoft.Health.Fhir.Liquid.Converter.UnitTests.FilterTests
{
    public class LiquidCompatibilityTests
    {
        private static string Render(string expression, object value = null) => new Processor().Render(expression, value);

        [Theory]
        [InlineData(0, "false")]
        [InlineData(-42, "false")]
        [InlineData(12.5, "false")]
        [InlineData("-17", "false")]
        [InlineData(" 12.5 ", "false")]
        [InlineData("+2.5e3", "false")]
        [InlineData("abc", "true")]
        [InlineData(true, "true")]
        [InlineData(false, "true")]
        [InlineData("", "true")]
        [InlineData(" \t ", "true")]
        [InlineData(null, "true")]
        [InlineData("NaN", "true")]
        [InlineData(double.NaN, "true")]
        [InlineData("Infinity", "true")]
        [InlineData("-Infinity", "true")]
        [InlineData(double.PositiveInfinity, "true")]
        [InlineData(double.NegativeInfinity, "true")]
        [InlineData("1e9999", "true")]
        [InlineData("1,5", "true")]
        [InlineData("1,000.50", "true")]
        [InlineData("1 000,50", "true")]
        public void IsNanTestsForFiniteInvariantNumbers(object input, string expected)
        {
            Assert.Equal(expected, Render("{{ value | is_nan }}", input));
        }

        [Theory]
        [InlineData("sv-SE")]
        [InlineData("en-US")]
        public void NumericBindingsRemainDistinctAcrossCultures(string culture)
        {
            var previous = CultureInfo.CurrentCulture;
            try
            {
                CultureInfo.CurrentCulture = CultureInfo.GetCultureInfo(culture);
                Assert.Equal("false|false|true|true|true", Render(
                    "{{ value | is_nan }}|{{ '1.5' | is_nan }}|{{ '1,5' | is_nan }}|{{ nil | is_nan }}|{{ absent | is_nan }}", 1.5m));
                Assert.Equal("is_na_n", Template.NamingConvention.GetMemberName(nameof(Filters.IsNaN)));
                Assert.Equal("true|false|true|true", Render(
                    "{{ 42 | is_na_n }}|{{ true | is_na_n }}|{{ 'NaN' | is_na_n }}|{{ '1,5' | is_na_n }}"));
                Assert.True(Filters.IsNaN("42"));
                Assert.False(Filters.IsNaN("abc"));
            }
            finally
            {
                CultureInfo.CurrentCulture = previous;
            }
        }

        [Theory]
        [InlineData("'CodeSystem/demo'", "/fhir/CodeSystem/demo")]
        [InlineData("'CodeSystem/[p0]', 'demo'", "/fhir/CodeSystem/demo")]
        [InlineData("'CodeSystem/[p0]?code=[p1]', value, 42", "/fhir/CodeSystem/demo?code=42")]
        [InlineData("'CodeSystem?code=[p1]&system=[p0]&alias=[p1]', 'a%2Fb', 'x%20y'", "/fhir/CodeSystem?code=x%20y&system=a%2Fb&alias=x%20y")]
        public async Task TerminologyUsesExpectedGet(string arguments, string expected)
        {
            var result = await Respond(arguments, "200 OK", "{\"resourceType\":\"CodeSystem\",\"id\":\"demo\",\"status\":\"active\",\"content\":\"not-present\"}");
            Assert.Equal("GET " + expected + " HTTP/1.1", result.Request);
            Assert.Null(result.Error);
            Assert.Equal("demo", result.Id);
        }

        [Theory]
        [InlineData("404 Not Found", "{\"resourceType\":\"OperationOutcome\",\"issue\":[{\"severity\":\"error\",\"code\":\"not-found\"}]}")]
        [InlineData("200 OK", "not-json")]
        public async Task SubstitutionsPreserveFixedRequestErrors(string status, string body)
        {
            var fixedResult = await Respond("'CodeSystem/demo'", status, body);
            var positional = await Respond("'CodeSystem/[p0]', 'demo'", status, body);
            Assert.Equal(fixedResult.Request, positional.Request);
            Assert.NotNull(fixedResult.Error);
            Assert.Equal(fixedResult.Error.GetBaseException().GetType(), positional.Error?.GetBaseException().GetType());
        }

        [Theory]
        [InlineData("'CodeSystem/[p0]'")]
        [InlineData("'CodeSystem/[p0]', nil")]
        [InlineData("' //example.invalid/[p0]', 'a'")]
        [InlineData("'CodeSystem/[p0]/[p2]', 'a'")]
        [InlineData("'CodeSystem/[p0]', 'a#b'")]
        [InlineData("'CodeSystem/[p0]', ''")]
        [InlineData("'CodeSystem/[p0]', 'a&other=b'")]
        [InlineData("'CodeSystem/[p0]', 'a%2'")]
        [InlineData("'CodeSystem/[p0]', '%2E%2E'")]
        [InlineData("'CodeSystem/[p0]', '../escape'")]
        [InlineData("'CodeSystem/[p1]', 'a'")]
        [InlineData("'CodeSystem/[p0]/[p2]', 'a', 'b'")]
        [InlineData("'CodeSystem/[p0]/[p1]', 'a'")]
        [InlineData("'CodeSystem/[p0]', 'a', 'b'")]
        [InlineData("'https://example.invalid/[p0]', 'a'")]
        [InlineData("'//example.invalid/[p0]', 'a'")]
        public void InvalidSubstitutionsFailBeforeClientConstruction(string arguments)
        {
            var error = Assert.ThrowsAny<Exception>(() => Render("{{ 'invalid-base' | fhir_terminology_client: " + arguments + " }}"));
            Assert.IsType<ArgumentException>(error.GetBaseException());
        }

        [Fact]
        public void ExtraArgumentsAreRejected()
        {
            var error = Assert.ThrowsAny<Exception>(() =>
                Render("{{ 'invalid-base' | fhir_terminology_client: 'CodeSystem/[p0]', 'a', 'b', 'c' }}"));
            Assert.IsNotType<UriFormatException>(error.GetBaseException());
        }

        private static async Task<(string Request, string Id, Exception Error)> Respond(string arguments, string status, string body)
        {
            using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(15));
            using var listener = new TcpListener(IPAddress.Loopback, 0);
            listener.Start();
            string server = $"http://127.0.0.1:{((IPEndPoint)listener.LocalEndpoint).Port}/fhir/";
            var rendering = Task.Run(() => Render("{% assign term = '" + server + "' | fhir_terminology_client: " + arguments + " %}{{ term.id }}", "demo"));
            var connection = listener.AcceptTcpClientAsync(timeout.Token).AsTask();
            if (await Task.WhenAny(connection, rendering) == rendering)
            {
                throw new InvalidOperationException("Expected a loopback request. Render returned " + await rendering);
            }

            using var client = await connection;
            using var stream = client.GetStream();
            using var reader = new StreamReader(stream, Encoding.ASCII, leaveOpen: true);
            string request = await reader.ReadLineAsync(timeout.Token);
            while (!string.IsNullOrEmpty(await reader.ReadLineAsync(timeout.Token)))
            {
            }

            string response = $"HTTP/1.1 {status}\r\nContent-Type: application/fhir+json; charset=UTF-8\r\nContent-Length: {Encoding.UTF8.GetByteCount(body)}\r\nConnection: close\r\n\r\n{body}";
            await stream.WriteAsync(Encoding.UTF8.GetBytes(response), timeout.Token);
            string id = null;
            var error = await Record.ExceptionAsync(async () => { id = await rendering.WaitAsync(timeout.Token); });
            return (request, id, error);
        }

        // Use the processor's actual filter registration, including the JSON context.
        private sealed class Processor : JsonProcessor
        {
            public Processor()
                : base(new ProcessorSettings(), FhirConverterLogging.CreateLogger<JsonProcessor>())
            {
            }

            public string Render(string expression, object value)
            {
                var provider = new TemplateProvider(new List<Dictionary<string, Template>> { new Dictionary<string, Template>() });
                var context = CreateContext(provider, new Dictionary<string, object> { ["value"] = value }, "Root");
                return Template.Parse(expression).Render(RenderParameters.FromContext(context, CultureInfo.InvariantCulture));
            }
        }
    }
}
