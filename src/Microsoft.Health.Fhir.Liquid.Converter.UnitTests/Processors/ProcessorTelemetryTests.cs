using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Threading;
using DotLiquid;
using Microsoft.Extensions.Logging;
using Microsoft.Health.Fhir.Liquid.Converter.Models;
using Microsoft.Health.Fhir.Liquid.Converter.Parsers;
using Microsoft.Health.Fhir.Liquid.Converter.Processors;
using Xunit;

namespace Microsoft.Health.Fhir.Liquid.Converter.UnitTests.Processors
{
    public class ProcessorTelemetryTests
    {
        [Theory]
        [InlineData(true)]
        [InlineData(false)]
        public void ConversionLogsTheOriginalMetricsOnlyWhenEnabled(bool enabled)
        {
            var logger = new RecordingLogger();
            var processor = new JsonProcessor(new ProcessorSettings { EnableTelemetryLogger = enabled }, logger);
            var templates = new TemplateProvider(new List<Dictionary<string, Template>>
            {
                new Dictionary<string, Template> { { "root", Template.Parse("{\"resourceType\":\"Patient\"}") } },
            });

            processor.Convert("{}", "root", templates);

            if (!enabled)
            {
                Assert.Empty(logger.Events);
                return;
            }

            Assert.Equal(
                new[] { "InputDeserializationDuration", "TemplateRetrievalDuration", "TemplateRenderDuration", "PostProcessDuration", "TotalDuration" },
                logger.Events.Select(e => e.Metric));
            Assert.All(logger.Events, e => Assert.InRange(e.Duration, 0, logger.Events.Last().Duration));
        }

        [Theory]
        [InlineData(true)]
        [InlineData(false)]
        public void ParserFailureClosesBothScopesAndPreservesTheException(bool enabled)
        {
            var logger = new RecordingLogger();
            var parser = new FailingParser();
            var processor = new JsonProcessor(new ProcessorSettings { EnableTelemetryLogger = enabled }, parser, logger);
            var outer = Stopwatch.StartNew();
            var error = Assert.Throws<FormatException>(() => processor.Convert("{}", "root", null, CancellationToken.None));
            outer.Stop();

            Assert.Same(parser.Error, error);
            if (!enabled)
            {
                Assert.Empty(logger.Events);
                return;
            }

            Assert.Equal(new[] { "InputDeserializationDuration", "TotalDuration" }, logger.Events.Select(e => e.Metric));

            // The measured inner and outer intervals bound the durations without assuming a scheduling latency.
            Assert.InRange(logger.Events[0].Duration, parser.ElapsedMilliseconds, logger.Events[1].Duration);
            Assert.InRange(logger.Events[1].Duration, logger.Events[0].Duration, outer.Elapsed.TotalMilliseconds);
        }

        private class FailingParser : IDataParser
        {
            public FormatException Error { get; } = new FormatException();

            public double ElapsedMilliseconds { get; private set; }

            public object Parse(string data)
            {
                var timer = Stopwatch.StartNew();
                Thread.Sleep(15);
                ElapsedMilliseconds = timer.Elapsed.TotalMilliseconds;
                throw Error;
            }
        }

        private class TelemetryEvent
        {
            public string Metric { get; init; }

            public double Duration { get; init; }
        }

        private class RecordingLogger : ILogger<JsonProcessor>
        {
            public List<TelemetryEvent> Events { get; } = new List<TelemetryEvent>();

            public IDisposable BeginScope<TState>(TState state) => null;

            public bool IsEnabled(LogLevel logLevel) => true;

            public void Log<TState>(LogLevel level, EventId id, TState state, Exception error, Func<TState, Exception, string> formatter)
            {
                Assert.Equal(LogLevel.Information, level);
                var fields = Assert.IsAssignableFrom<IEnumerable<KeyValuePair<string, object>>>(state).ToDictionary(p => p.Key, p => p.Value);
                Assert.Equal("{Metric}: {Duration} milliseconds.", fields["{OriginalFormat}"]);
                Events.Add(new TelemetryEvent
                {
                    Metric = Assert.IsType<string>(fields["Metric"]),
                    Duration = Assert.IsType<double>(fields["Duration"]),
                });
            }
        }
    }
}
