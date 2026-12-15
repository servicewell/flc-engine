// -------------------------------------------------------------------------------------------------
// Copyright (c) Service Well AB.
// Modifications licensed under the Apache License, Version 2.0. See LICENSE in the repo root.
// -------------------------------------------------------------------------------------------------
using FLC.PackageManagement.Services;
using FLC.PackageManagement.Services.Interfaces;
using Microsoft.Extensions.DependencyInjection;

namespace FLC.PackageManagement.Extensions
{
    public static class PackageManagementServiceCollectionExtensions
    {
        /// <summary>
        /// Registers archive reading and Library extraction for callers that supply their own files.
        /// </summary>
        /// <param name="services">The service collection to register PackageManagement services into.</param>
        /// <returns>The same <see cref="IServiceCollection"/> instance for chaining.</returns>
        public static IServiceCollection AddPackageManagement(this IServiceCollection services)
        {
            services.AddScoped<IExtractService, ExtractService>();
            services.AddScoped<ILibraryService, LibraryService>();
            return services;
        }
    }
}
