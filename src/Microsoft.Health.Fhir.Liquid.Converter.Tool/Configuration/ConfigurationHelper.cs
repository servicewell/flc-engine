// -------------------------------------------------------------------------------------------------
// Copyright (c) Service Well AB.
// Modifications licensed under the Apache License, Version 2.0. See LICENSE in the repo root.
// -------------------------------------------------------------------------------------------------
using System;
using Microsoft.Extensions.Configuration;

namespace Microsoft.Health.Fhir.Liquid.Converter.Tool.Configuration;

public static class ConfigurationHelper
{
    public static IConfiguration BuildConfiguration(string environmentVariableName = "DOTNET_ENVIRONMENT")
    {
        var environment = Environment.GetEnvironmentVariable(environmentVariableName);

        return new ConfigurationBuilder()
            .AddJsonFile("appsettings.json", optional: true, reloadOnChange: false)
            .AddJsonFile($"appsettings.{environment}.json", optional: true, reloadOnChange: false)
            .AddEnvironmentVariables()
            .Build();
    }
}
