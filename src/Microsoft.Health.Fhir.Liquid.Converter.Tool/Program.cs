// -------------------------------------------------------------------------------------------------
// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT License (MIT). See LICENSE in the repo root for license information.
//
// Modifications Copyright (c) Service Well AB.
// Modifications licensed under the Apache License, Version 2.0. See LICENSE in the repo root.
// -------------------------------------------------------------------------------------------------

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Threading.Tasks;
using CommandLine;
using Microsoft.Extensions.Configuration;
using Microsoft.Health.Fhir.Liquid.Converter.Exceptions;
using Microsoft.Health.Fhir.Liquid.Converter.Tool.Configuration;
using Microsoft.Health.Fhir.Liquid.Converter.Tool.Models;

namespace Microsoft.Health.Fhir.Liquid.Converter.Tool
{
    public class Program
    {
        public static Task<int> Main(string[] args)
        {
#if DEBUG
            var appSettings = GetAppSettings();
            if (appSettings.AllowDebuggerLaunch && !Debugger.IsAttached)
            {
                Debugger.Launch();
                Console.WriteLine("Debugger attached, waiting for input...");
                Console.ReadLine();
            }
#endif
            try
            {
                // Use the verb parser even with one verb so unknown commands cannot run a conversion.
                var parseResult = Parser.Default.ParseArguments(args, typeof(ConverterOptions));
                parseResult.WithParsed<ConverterOptions>(ConverterLogicHandler.Convert);
                parseResult.WithNotParsed(HandleOptionsParseError);
                return Task.FromResult(0);
            }
            catch (PostprocessException ex)
            {
                Console.Error.WriteLine($"PostProcess failed: {ex.Message}");
                return Task.FromResult((int)ex.FhirConverterErrorCode);
            }
            catch (Exception ex)
            {
                Console.Error.WriteLine($"Process failed: {ex.Message}");
                return Task.FromResult(-1);
            }
        }

        private static AppSettings GetAppSettings()
        {
            var configuration = ConfigurationHelper.BuildConfiguration();
            return configuration.Get<AppSettings>();
        }

        private static void HandleOptionsParseError(IEnumerable<Error> errors)
        {
            if (!errors.IsHelp() && !errors.IsVersion())
            {
                throw new InputParameterException(@"The input option is invalid.");
            }
        }
    }
}