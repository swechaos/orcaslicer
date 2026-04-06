// OrcaSlicerBridge.mm
// Objective-C++ implementation bridging libslic3r to iOS.
//
// This file contains the Objective-C++ wrappers that translate between
// the native Swift/ObjC interfaces and the C++ libslic3r engine.

#import "OrcaSlicerBridge.h"

#include <string>
#include <memory>

#include "libslic3r/Model.hpp"
#include "libslic3r/Print.hpp"
#include "libslic3r/Config.hpp"
#include "libslic3r/PrintConfig.hpp"
#include "libslic3r/Format/STL.hpp"
#include "libslic3r/Format/3mf.hpp"
#include "libslic3r/Format/OBJ.hpp"
#include "libslic3r/Format/AMF.hpp"
#include "libslic3r/Format/STEP.hpp"
#include "libslic3r/GCode.hpp"
#include "libslic3r/Platform.hpp"

static NSString *const OrcaSlicerErrorDomain = @"com.orcaslicer.ios";

#pragma mark - OrcaPrintConfig

@implementation OrcaPrintConfig {
    std::unique_ptr<Slic3r::DynamicPrintConfig> _config;
}

+ (instancetype)defaultConfig {
    OrcaPrintConfig *config = [[OrcaPrintConfig alloc] init];
    config->_config = std::make_unique<Slic3r::DynamicPrintConfig>(Slic3r::DynamicPrintConfig::full_print_config());
    return config;
}

+ (nullable instancetype)configFromPresetAtPath:(NSString *)path error:(NSError **)error {
    OrcaPrintConfig *config = [[OrcaPrintConfig alloc] init];
    config->_config = std::make_unique<Slic3r::DynamicPrintConfig>();

    try {
        std::string cppPath = [path UTF8String];
        config->_config->load(cppPath);
    } catch (const std::exception &e) {
        if (error) {
            *error = [NSError errorWithDomain:OrcaSlicerErrorDomain
                                         code:1001
                                     userInfo:@{NSLocalizedDescriptionKey:
                                         [NSString stringWithUTF8String:e.what()]}];
        }
        return nil;
    }
    return config;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _config = std::make_unique<Slic3r::DynamicPrintConfig>();
    }
    return self;
}

- (BOOL)setValue:(id)value forKey:(NSString *)key error:(NSError **)error {
    try {
        std::string cppKey = [key UTF8String];

        if ([value isKindOfClass:[NSNumber class]]) {
            NSNumber *num = (NSNumber *)value;
            // Try setting as double first (covers layer_height, infill_density, etc.)
            _config->set_deserialize(cppKey, std::to_string([num doubleValue]));
        } else if ([value isKindOfClass:[NSString class]]) {
            _config->set_deserialize(cppKey, [value UTF8String]);
        } else {
            if (error) {
                *error = [NSError errorWithDomain:OrcaSlicerErrorDomain
                                             code:1002
                                         userInfo:@{NSLocalizedDescriptionKey:
                                             @"Unsupported value type for config key"}];
            }
            return NO;
        }
        return YES;
    } catch (const std::exception &e) {
        if (error) {
            *error = [NSError errorWithDomain:OrcaSlicerErrorDomain
                                         code:1003
                                     userInfo:@{NSLocalizedDescriptionKey:
                                         [NSString stringWithUTF8String:e.what()]}];
        }
        return NO;
    }
}

- (nullable id)valueForConfigKey:(NSString *)key {
    try {
        std::string cppKey = [key UTF8String];
        std::string val = _config->opt_serialize(cppKey);
        return [NSString stringWithUTF8String:val.c_str()];
    } catch (...) {
        return nil;
    }
}

- (NSDictionary<NSString *, id> *)toDictionary {
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    for (const std::string &key : _config->keys()) {
        try {
            std::string val = _config->opt_serialize(key);
            dict[[NSString stringWithUTF8String:key.c_str()]] =
                [NSString stringWithUTF8String:val.c_str()];
        } catch (...) {
            // Skip keys that fail to serialize
        }
    }
    return [dict copy];
}

- (Slic3r::DynamicPrintConfig &)cppConfig {
    return *_config;
}

@end

#pragma mark - OrcaModel

@implementation OrcaModel {
    std::unique_ptr<Slic3r::Model> _model;
}

+ (nullable instancetype)modelFromFileAtPath:(NSString *)path error:(NSError **)error {
    OrcaModel *model = [[OrcaModel alloc] init];

    try {
        std::string cppPath = [path UTF8String];
        Slic3r::Model loadedModel;

        // Detect format from extension
        NSString *ext = [[path pathExtension] lowercaseString];

        if ([ext isEqualToString:@"stl"]) {
            if (!Slic3r::load_stl(cppPath.c_str(), &loadedModel)) {
                @throw [NSException exceptionWithName:@"LoadError"
                                               reason:@"Failed to load STL file"
                                             userInfo:nil];
            }
        } else if ([ext isEqualToString:@"3mf"]) {
            Slic3r::DynamicPrintConfig config;
            Slic3r::ConfigSubstitutionContext ctx(Slic3r::ForwardCompatibilitySubstitutionRule::Enable);
            loadedModel = Slic3r::Model::read_from_file(cppPath, &config, &ctx);
        } else if ([ext isEqualToString:@"obj"]) {
            loadedModel = Slic3r::Model::read_from_file(cppPath);
        } else if ([ext isEqualToString:@"amf"]) {
            Slic3r::DynamicPrintConfig config;
            Slic3r::ConfigSubstitutionContext ctx(Slic3r::ForwardCompatibilitySubstitutionRule::Enable);
            loadedModel = Slic3r::Model::read_from_file(cppPath, &config, &ctx);
        } else if ([ext isEqualToString:@"step"] || [ext isEqualToString:@"stp"]) {
            loadedModel = Slic3r::Model::read_from_file(cppPath);
        } else {
            if (error) {
                *error = [NSError errorWithDomain:OrcaSlicerErrorDomain
                                             code:2001
                                         userInfo:@{NSLocalizedDescriptionKey:
                                             [NSString stringWithFormat:@"Unsupported file format: %@", ext]}];
            }
            return nil;
        }

        model->_model = std::make_unique<Slic3r::Model>(std::move(loadedModel));
    } catch (const std::exception &e) {
        if (error) {
            *error = [NSError errorWithDomain:OrcaSlicerErrorDomain
                                         code:2002
                                     userInfo:@{NSLocalizedDescriptionKey:
                                         [NSString stringWithUTF8String:e.what()]}];
        }
        return nil;
    }

    return model;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _model = std::make_unique<Slic3r::Model>();
    }
    return self;
}

- (NSUInteger)objectCount {
    return _model->objects.size();
}

- (NSUInteger)triangleCount {
    size_t count = 0;
    for (const auto *obj : _model->objects) {
        for (const auto *vol : obj->volumes) {
            count += vol->mesh().facets_count();
        }
    }
    return count;
}

- (NSArray<NSNumber *> *)boundingBox {
    if (_model->objects.empty()) {
        return @[@0, @0, @0, @0, @0, @0];
    }

    auto bb = _model->bounding_box_exact();
    return @[
        @(bb.min.x()), @(bb.min.y()), @(bb.min.z()),
        @(bb.max.x()), @(bb.max.y()), @(bb.max.z())
    ];
}

- (void)centerModel {
    for (auto *obj : _model->objects) {
        obj->center_around_origin();
    }
}

- (void)scaleUniform:(double)factor {
    for (auto *obj : _model->objects) {
        for (auto *instance : obj->instances) {
            instance->set_scaling_factor(Slic3r::Vec3d(factor, factor, factor));
        }
    }
}

- (void)rotateZ:(double)radians {
    for (auto *obj : _model->objects) {
        for (auto *instance : obj->instances) {
            instance->set_rotation(Slic3r::Vec3d(0, 0, radians));
        }
    }
}

- (void)translateX:(double)x y:(double)y z:(double)z {
    for (auto *obj : _model->objects) {
        for (auto *instance : obj->instances) {
            instance->set_offset(Slic3r::Vec3d(x, y, z));
        }
    }
}

- (nullable NSData *)vertexDataForObjectAtIndex:(NSUInteger)index {
    if (index >= _model->objects.size()) {
        return nil;
    }

    const auto *obj = _model->objects[index];
    if (obj->volumes.empty()) {
        return nil;
    }

    // Collect all vertices with normals from all volumes
    NSMutableData *data = [NSMutableData data];

    for (const auto *vol : obj->volumes) {
        const auto &mesh = vol->mesh();
        auto its = mesh.its;

        // Calculate per-face normals and emit triangles
        for (size_t i = 0; i < its.indices.size(); ++i) {
            const auto &face = its.indices[i];
            const auto &v0 = its.vertices[face[0]];
            const auto &v1 = its.vertices[face[1]];
            const auto &v2 = its.vertices[face[2]];

            // Face normal
            auto edge1 = v1 - v0;
            auto edge2 = v2 - v0;
            auto normal = edge1.cross(edge2).normalized();

            // Emit 3 vertices with the face normal (flat shading)
            float vertex_data[6];

            // Vertex 0
            vertex_data[0] = v0.x(); vertex_data[1] = v0.y(); vertex_data[2] = v0.z();
            vertex_data[3] = normal.x(); vertex_data[4] = normal.y(); vertex_data[5] = normal.z();
            [data appendBytes:vertex_data length:sizeof(vertex_data)];

            // Vertex 1
            vertex_data[0] = v1.x(); vertex_data[1] = v1.y(); vertex_data[2] = v1.z();
            [data appendBytes:vertex_data length:sizeof(vertex_data)];

            // Vertex 2
            vertex_data[0] = v2.x(); vertex_data[1] = v2.y(); vertex_data[2] = v2.z();
            [data appendBytes:vertex_data length:sizeof(vertex_data)];
        }
    }

    return [data copy];
}

- (Slic3r::Model &)cppModel {
    return *_model;
}

@end

#pragma mark - OrcaSliceResult

@implementation OrcaSliceResult {
    NSString *_gcodeFilePath;
    NSUInteger _layerCount;
    NSTimeInterval _estimatedPrintTime;
    double _estimatedFilamentMM;
    double _estimatedFilamentGrams;
}

- (instancetype)initWithGCodePath:(NSString *)path
                       layerCount:(NSUInteger)layers
                        printTime:(NSTimeInterval)time
                       filamentMM:(double)mm
                    filamentGrams:(double)grams {
    self = [super init];
    if (self) {
        _gcodeFilePath = [path copy];
        _layerCount = layers;
        _estimatedPrintTime = time;
        _estimatedFilamentMM = mm;
        _estimatedFilamentGrams = grams;
    }
    return self;
}

- (NSUInteger)layerCount { return _layerCount; }
- (NSTimeInterval)estimatedPrintTime { return _estimatedPrintTime; }
- (double)estimatedFilamentMM { return _estimatedFilamentMM; }
- (double)estimatedFilamentGrams { return _estimatedFilamentGrams; }

- (BOOL)exportGCodeToPath:(NSString *)path error:(NSError **)error {
    NSFileManager *fm = [NSFileManager defaultManager];

    if (![fm fileExistsAtPath:_gcodeFilePath]) {
        if (error) {
            *error = [NSError errorWithDomain:OrcaSlicerErrorDomain
                                         code:3001
                                     userInfo:@{NSLocalizedDescriptionKey:
                                         @"GCode file no longer exists"}];
        }
        return NO;
    }

    NSError *copyError = nil;
    // Remove destination if it exists
    if ([fm fileExistsAtPath:path]) {
        [fm removeItemAtPath:path error:nil];
    }

    if (![fm copyItemAtPath:_gcodeFilePath toPath:path error:&copyError]) {
        if (error) *error = copyError;
        return NO;
    }

    return YES;
}

- (nullable NSString *)gcodeString {
    return [NSString stringWithContentsOfFile:_gcodeFilePath
                                    encoding:NSUTF8StringEncoding
                                       error:nil];
}

@end

#pragma mark - OrcaSlicingEngine

@implementation OrcaSlicingEngine {
    OrcaSliceStatus _status;
    BOOL _cancelRequested;
}

static OrcaSlicingEngine *_sharedEngine = nil;

+ (void)initialize {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Slic3r::detect_platform();
        _sharedEngine = [[OrcaSlicingEngine alloc] init];
    });
}

+ (instancetype)sharedEngine {
    return _sharedEngine;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _status = OrcaSliceStatusIdle;
        _cancelRequested = NO;
    }
    return self;
}

- (OrcaSliceStatus)status {
    return _status;
}

- (void)sliceModel:(OrcaModel *)model
            config:(OrcaPrintConfig *)config
          progress:(nullable OrcaSliceProgressBlock)progressBlock
        completion:(void (^)(OrcaSliceResult * _Nullable, NSError * _Nullable))completion {

    _status = OrcaSliceStatusSlicing;
    _cancelRequested = NO;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        @autoreleasepool {
            OrcaSliceResult *result = nil;
            NSError *sliceError = nil;

            try {
                auto &cppModel = [model cppModel];
                auto &cppConfig = [config cppConfig];

                // Create a Print object and configure it
                Slic3r::Print print;
                print.apply(cppModel, cppConfig);

                // Report initial progress
                if (progressBlock) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        progressBlock(0.05, @"Validating model...");
                    });
                }

                // Validate
                auto warnings = print.validate();

                if (self->_cancelRequested) {
                    self->_status = OrcaSliceStatusCancelled;
                    dispatch_async(dispatch_get_main_queue(), ^{
                        completion(nil, [NSError errorWithDomain:OrcaSlicerErrorDomain
                                                           code:4001
                                                       userInfo:@{NSLocalizedDescriptionKey:
                                                           @"Slicing was cancelled"}]);
                    });
                    return;
                }

                if (progressBlock) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        progressBlock(0.1, @"Processing slices...");
                    });
                }

                // Process (slice)
                print.process();

                if (self->_cancelRequested) {
                    self->_status = OrcaSliceStatusCancelled;
                    dispatch_async(dispatch_get_main_queue(), ^{
                        completion(nil, [NSError errorWithDomain:OrcaSlicerErrorDomain
                                                           code:4001
                                                       userInfo:@{NSLocalizedDescriptionKey:
                                                           @"Slicing was cancelled"}]);
                    });
                    return;
                }

                if (progressBlock) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        progressBlock(0.7, @"Generating GCode...");
                    });
                }

                // Export GCode to a temporary file
                NSString *tempDir = NSTemporaryDirectory();
                NSString *gcodeFileName = [NSString stringWithFormat:@"orca_slice_%@.gcode",
                                          [[NSUUID UUID] UUIDString]];
                NSString *gcodePath = [tempDir stringByAppendingPathComponent:gcodeFileName];

                std::string cppGcodePath = [gcodePath UTF8String];
                print.export_gcode(cppGcodePath, nullptr, nullptr);

                if (progressBlock) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        progressBlock(1.0, @"Complete");
                    });
                }

                // Gather statistics
                auto stats = print.print_statistics();
                NSUInteger layerCount = 0;
                for (const auto *obj : print.objects()) {
                    layerCount = std::max(layerCount, (NSUInteger)obj->layers().size());
                }

                result = [[OrcaSliceResult alloc] initWithGCodePath:gcodePath
                                                        layerCount:layerCount
                                                         printTime:stats.estimated_normal_print_time_seconds
                                                        filamentMM:stats.total_used_filament
                                                     filamentGrams:stats.total_weight];

                self->_status = OrcaSliceStatusDone;
            } catch (const std::exception &e) {
                sliceError = [NSError errorWithDomain:OrcaSlicerErrorDomain
                                                code:4002
                                            userInfo:@{NSLocalizedDescriptionKey:
                                                [NSString stringWithUTF8String:e.what()]}];
                self->_status = OrcaSliceStatusError;
            }

            dispatch_async(dispatch_get_main_queue(), ^{
                completion(result, sliceError);
            });
        }
    });
}

- (void)cancelSlicing {
    _cancelRequested = YES;
}

- (NSArray<NSString *> *)availablePrinterPresets {
    // TODO: Scan bundled resources/profiles/ for printer presets
    return @[];
}

- (NSArray<NSString *> *)availableFilamentPresets {
    // TODO: Scan bundled resources/profiles/ for filament presets
    return @[];
}

- (nullable OrcaPrintConfig *)printerPresetNamed:(NSString *)name error:(NSError **)error {
    // TODO: Load from bundled profiles
    if (error) {
        *error = [NSError errorWithDomain:OrcaSlicerErrorDomain
                                     code:5001
                                 userInfo:@{NSLocalizedDescriptionKey:
                                     @"Preset loading not yet implemented"}];
    }
    return nil;
}

- (nullable OrcaPrintConfig *)filamentPresetNamed:(NSString *)name error:(NSError **)error {
    // TODO: Load from bundled profiles
    if (error) {
        *error = [NSError errorWithDomain:OrcaSlicerErrorDomain
                                     code:5002
                                 userInfo:@{NSLocalizedDescriptionKey:
                                     @"Preset loading not yet implemented"}];
    }
    return nil;
}

@end
