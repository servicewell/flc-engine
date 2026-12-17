// -------------------------------------------------------------------------------------------------
// Copyright (c) Service Well AB.
// Modifications licensed under the Apache License, Version 2.0. See LICENSE in the repo root.
// -------------------------------------------------------------------------------------------------

using System;
using System.Collections.Generic;
using System.IO;
using System.Threading.Tasks;
using Firely.Fhir.Packages;
using Hl7.Fhir.Serialization;
using Microsoft.Health.Fhir.Liquid.Converter.Exceptions;
using Microsoft.Health.Fhir.Liquid.Converter.Models;
using Microsoft.Health.Fhir.Liquid.Converter.Validators;
using Xunit;
using FhirModel = Hl7.Fhir.Model;

namespace Microsoft.Health.Fhir.Liquid.Converter.UnitTests.Validators
{
    public class ProfileValidatorTests
    {
        private const string FhirCorePackageName = "hl7.fhir.r4.core";
        private const string FhirCorePackageVersion = "4.0.1";
        // Resolve only the requested R4 definitions, even when other FHIR versions share the cache.
        private static readonly string R4Directory = Path.Combine(Platform.GetFhirPackageRoot(), $"{FhirCorePackageName}#{FhirCorePackageVersion}", "package");
        private static readonly Uri PackageServerUrl = new ("https://packages.fhir.org");
        private static readonly Lazy<Task> PackageInitialization = new Lazy<Task>(EnsureFhirCorePackageAsync);
        private static readonly Lazy<string> ExampleJson = new Lazy<string>(LoadExampleJson);

        public ProfileValidatorTests()
        {
            PackageInitialization.Value.GetAwaiter().GetResult();
        }

        [Fact]
        public void Validate_Should_Fail_For_Empty_Resource()
        {
            Assert.Throws<ArgumentNullException>(() => ProfileValidator.Validate(null));

            var originalError = Console.Error;
            using var errorWriter = new StringWriter();
            Console.SetError(errorWriter);

            try
            {
                ProfileValidator.Validate(new FhirModel.Patient(), R4Directory);
                var errorOutput = errorWriter.ToString();
                Assert.Contains("Warning: Skipping validation for Patient resource (id: unknown) - no Meta.Profile declaration found.", errorOutput);
            }
            finally
            {
                Console.SetError(originalError);
            }
        }

        [Fact]
        public void Validate_Should_Pass_For_Valid_Resource_With_Profile()
        {
            var taskExample = CreatePatientWithProfile();
            var exception = Record.Exception(() => ProfileValidator.Validate(taskExample, R4Directory));
            Assert.Null(exception);
        }

        [Fact]
        public void Validate_Should_Fail_For_Invalid_Resource_With_Profile()
        {
            var schedule = CreateNonCompliantSchedule();
            var ex = Assert.Throws<PostprocessException>(() => ProfileValidator.Validate(schedule, R4Directory));
            Assert.Equal(
                "Overall result: FAILURE (1 errors and 0 warnings)" + Environment.NewLine +
                "[ERROR] Missing required member: 'actor'(further diagnostics: ElementDefinition trace: Schedule) (at Schedule)" + Environment.NewLine,
                ex.Message);
            Assert.Equal(FhirConverterErrorCode.InvalidByProfileError, ex.FhirConverterErrorCode);
        }

        [Fact]
        public void Validate_Should_Pass_For_Empty_Bundle()
        {
            var bundle = new FhirModel.Bundle();
            var exception = Record.Exception(() => ProfileValidator.Validate(bundle, R4Directory));
            Assert.Null(exception);
        }

        [Fact]
        public void Validate_Should_Fail_For_Bundle_With_Empty_Entry()
        {
            var bundle = new FhirModel.Bundle
            {
                Entry = new List<FhirModel.Bundle.EntryComponent>
                {
                    new FhirModel.Bundle.EntryComponent { Resource = new FhirModel.Patient() },
                },
            };

            var originalError = Console.Error;
            using var errorWriter = new StringWriter();
            Console.SetError(errorWriter);

            try
            {
                ProfileValidator.Validate(bundle, R4Directory);
                var errorOutput = errorWriter.ToString();
                Assert.Contains("Warning: Skipping validation for Patient resource (id: unknown) - no Meta.Profile declaration found.", errorOutput);
            }
            finally
            {
                Console.SetError(originalError);
            }
        }

        [Fact]
        public void Validate_Should_Fail_For_Bundle_With_Invalid_Entry_With_Profile()
        {
            var patient = CreatePatientWithProfile();
            patient.Communication = new List<FhirModel.Patient.CommunicationComponent>
            {
                new FhirModel.Patient.CommunicationComponent
                {
                    // "Language" is required for patient communication, so this will cause a profile validation failure.
                    Preferred = true,
                },
            };
            var bundle = new FhirModel.Bundle
            {
                Entry = new List<FhirModel.Bundle.EntryComponent>
                {
                    new FhirModel.Bundle.EntryComponent { Resource = patient },
                },
            };

            var ex = Assert.Throws<PostprocessException>(() => ProfileValidator.Validate(bundle, R4Directory));
            Assert.Equal(
                "Validation failed for bundle entry 0: Overall result: FAILURE (1 errors and 0 warnings)" + Environment.NewLine +
                "[ERROR] Missing required member: 'language'(further diagnostics: ElementDefinition trace: Patient.communication) (at Patient.communication[0])" + Environment.NewLine,
                ex.Message);
            Assert.Equal(FhirConverterErrorCode.InvalidByProfileError, ex.FhirConverterErrorCode);
        }

        [Fact]
        public void Validate_Should_Pass_For_Bundle_With_Valid_Entry_With_Profile()
        {
            var patient = CreatePatientWithProfile();
            var bundle = new FhirModel.Bundle
            {
                Entry = new List<FhirModel.Bundle.EntryComponent>
                {
                    new FhirModel.Bundle.EntryComponent { Resource = patient },
                },
            };

            var exception = Record.Exception(() => ProfileValidator.Validate(bundle, R4Directory));
            Assert.Null(exception);
        }

        [Fact]
        public void Validate_Should_Fail_For_Bundle_With_Profile_With_Invalid_Entry_With_Profile()
        {
            var patient = CreatePatientWithProfile();
            patient.Communication = new List<FhirModel.Patient.CommunicationComponent>
            {
                new FhirModel.Patient.CommunicationComponent
                {
                    // "Language" is required for patient communication, so this will cause a profile validation failure.
                    Preferred = true,
                },
            };
            var bundle = new FhirModel.Bundle
            {
                Meta = new FhirModel.Meta
                {
                    Profile = new string[]
                    {
                        "http://hl7.org/fhir/StructureDefinition/Bundle",
                    },
                },
                Type = FhirModel.Bundle.BundleType.Collection,
                Entry = new List<FhirModel.Bundle.EntryComponent>
                {
                    new FhirModel.Bundle.EntryComponent { FullUrl = $"https://example.org/Patient/{patient.Id}", Resource = patient },
                },
            };

            var ex = Assert.Throws<PostprocessException>(() => ProfileValidator.Validate(bundle, R4Directory));
            Assert.Equal(
                "Overall result: FAILURE (1 errors and 0 warnings)" + Environment.NewLine +
                "[ERROR] Missing required member: 'language'(further diagnostics: ElementDefinition trace: Bundle.entry.resource->Patient.communication) (at Bundle.entry[0].resource[0].communication[0])" + Environment.NewLine,
                ex.Message);
            Assert.Equal(FhirConverterErrorCode.InvalidByProfileError, ex.FhirConverterErrorCode);
        }

        [Fact]
        public void Validate_Should_Pass_For_Bundle_With_Profile_With_Valid_Entry_With_Profile()
        {
            var patient = CreatePatientWithProfile();
            var bundle = new FhirModel.Bundle
            {
                Meta = new FhirModel.Meta
                {
                    Profile = new string[]
                    {
                        "http://hl7.org/fhir/StructureDefinition/Bundle",
                    },
                },
                Type = FhirModel.Bundle.BundleType.Collection,
                Entry = new List<FhirModel.Bundle.EntryComponent>
                {
                    new FhirModel.Bundle.EntryComponent { FullUrl = $"https://example.org/Patient/{patient.Id}", Resource = patient },
                },
            };

            var exception = Record.Exception(() => ProfileValidator.Validate(bundle, R4Directory));
            Assert.Null(exception);
        }

        [Fact]
        public async Task Validate_Should_Handle_Concurrent_Validation_For_Valid_Resources_With_Profile()
        {
            const int concurrentCalls = 16;
            var tasks = new List<Task>();

            for (int i = 0; i < concurrentCalls; i++)
            {
                tasks.Add(Task.Run(() =>
                {
                    var patient = CreatePatientWithProfile();
                    ProfileValidator.Validate(patient, R4Directory);
                }));
            }

            var exception = await Record.ExceptionAsync(() => Task.WhenAll(tasks)).ConfigureAwait(false);
            Assert.Null(exception);
        }

        [Fact]
        public void Validate_Should_Reject_Profiled_Collection_Without_FullUrl()
        {
            var bundle = new FhirModel.Bundle
            {
                Type = FhirModel.Bundle.BundleType.Collection,
                Meta = new FhirModel.Meta { Profile = new[] { "http://hl7.org/fhir/StructureDefinition/Bundle" } },
                Entry = new List<FhirModel.Bundle.EntryComponent>
                {
                    new FhirModel.Bundle.EntryComponent { Resource = CreatePatientWithProfile() },
                },
            };

            var ex = Assert.Throws<PostprocessException>(() => ProfileValidator.Validate(bundle, R4Directory));
            Assert.Equal(FhirConverterErrorCode.InvalidByProfileError, ex.FhirConverterErrorCode);
            Assert.Contains("bdl-15", ex.Message);
            Assert.Contains("Bundle.entry.fullUrl", ex.Message);
        }

        private static FhirModel.Schedule CreateNonCompliantSchedule()
        {
            return new FhirModel.Schedule
            {
                Meta = new FhirModel.Meta
                {
                    Profile = new string[]
                    {
                        "http://hl7.org/fhir/StructureDefinition/Schedule",
                    },
                },

                // FHIR Schedule requires at least one actor to be compliant.
                Actor = new List<FhirModel.ResourceReference>(),
            };
        }

        private static string LoadExampleJson()
        {
            return File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "TestData", "Expected", "ExamplePatient.json"));
        }

        private static async Task EnsureFhirCorePackageAsync()
        {
            IPackageCache packageCache = new DiskPackageCache(Platform.GetFhirPackageRoot());
            var packageReference = new PackageReference(FhirCorePackageName, FhirCorePackageVersion);
            if (await packageCache.IsInstalled(packageReference).ConfigureAwait(false))
            {
                return;
            }

            var packageClient = new PackageClient(new FhirPackageUrlProvider(PackageServerUrl.ToString()));
            var packageBytes = await packageClient.GetPackage(packageReference).ConfigureAwait(false);
            var packageFilePath = Path.GetTempFileName();
            try
            {
                await File.WriteAllBytesAsync(packageFilePath, packageBytes).ConfigureAwait(false);
                await packageCache.Install(packageReference, packageFilePath).ConfigureAwait(false);
            }
            finally
            {
                File.Delete(packageFilePath);
            }
        }

        private static FhirModel.Patient CreatePatientWithProfile()
        {
            var fhirJsonParser = new FhirJsonParser();
            var patient = fhirJsonParser.Parse<FhirModel.Patient>(ExampleJson.Value);
            patient.Meta = new FhirModel.Meta { Profile = new[] { "http://hl7.org/fhir/StructureDefinition/Patient" } };
            return patient;
        }
    }
}
