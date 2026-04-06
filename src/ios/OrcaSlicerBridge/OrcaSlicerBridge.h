// OrcaSlicerBridge.h
// Objective-C interface to libslic3r for iOS applications.
//
// This bridge exposes the core slicing engine to Swift/Objective-C code,
// enabling iOS apps to load 3D models, configure print settings, and
// generate GCode without depending on wxWidgets or desktop OpenGL.

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

#pragma mark - Enumerations

typedef NS_ENUM(NSInteger, OrcaModelFormat) {
    OrcaModelFormatSTL,
    OrcaModelFormat3MF,
    OrcaModelFormatOBJ,
    OrcaModelFormatSTEP,
    OrcaModelFormatAMF,
};

typedef NS_ENUM(NSInteger, OrcaSliceStatus) {
    OrcaSliceStatusIdle,
    OrcaSliceStatusSlicing,
    OrcaSliceStatusDone,
    OrcaSliceStatusError,
    OrcaSliceStatusCancelled,
};

#pragma mark - Progress Callback

typedef void (^OrcaSliceProgressBlock)(double progress, NSString *stage);

#pragma mark - OrcaPrintConfig

/// Wraps Slic3r::DynamicPrintConfig for print settings.
@interface OrcaPrintConfig : NSObject

/// Load a preset configuration from a JSON file path.
+ (nullable instancetype)configFromPresetAtPath:(NSString *)path
                                          error:(NSError **)error;

/// Create a default configuration.
+ (instancetype)defaultConfig;

/// Set a configuration value by key (e.g., "layer_height", "infill_density").
- (BOOL)setValue:(id)value forKey:(NSString *)key error:(NSError **)error;

/// Get a configuration value by key.
- (nullable id)valueForConfigKey:(NSString *)key;

/// Serialize configuration to a dictionary.
- (NSDictionary<NSString *, id> *)toDictionary;

@end

#pragma mark - OrcaModel

/// Represents a loaded 3D model (wraps Slic3r::Model).
@interface OrcaModel : NSObject

/// Load a model from a file path. Supports STL, 3MF, OBJ, AMF, STEP.
+ (nullable instancetype)modelFromFileAtPath:(NSString *)path
                                       error:(NSError **)error;

/// Number of objects in the model.
@property (nonatomic, readonly) NSUInteger objectCount;

/// Total triangle count across all objects.
@property (nonatomic, readonly) NSUInteger triangleCount;

/// Bounding box as [minX, minY, minZ, maxX, maxY, maxZ].
@property (nonatomic, readonly) NSArray<NSNumber *> *boundingBox;

/// Center the model on the origin.
- (void)centerModel;

/// Scale the model uniformly.
- (void)scaleUniform:(double)factor;

/// Rotate around Z axis (radians).
- (void)rotateZ:(double)radians;

/// Translate the model.
- (void)translateX:(double)x y:(double)y z:(double)z;

/// Get raw vertex data for rendering (interleaved position + normal, float[6] per vertex).
/// Returns nil if model is empty.
- (nullable NSData *)vertexDataForObjectAtIndex:(NSUInteger)index;

@end

#pragma mark - OrcaSliceResult

/// Holds the result of a slicing operation.
@interface OrcaSliceResult : NSObject

/// Total number of layers in the sliced output.
@property (nonatomic, readonly) NSUInteger layerCount;

/// Estimated print time in seconds.
@property (nonatomic, readonly) NSTimeInterval estimatedPrintTime;

/// Estimated filament usage in millimeters.
@property (nonatomic, readonly) double estimatedFilamentMM;

/// Estimated filament usage in grams.
@property (nonatomic, readonly) double estimatedFilamentGrams;

/// Export generated GCode to a file at the specified path.
- (BOOL)exportGCodeToPath:(NSString *)path error:(NSError **)error;

/// Get GCode as a string (for smaller files; use exportGCodeToPath: for large files).
- (nullable NSString *)gcodeString;

@end

#pragma mark - OrcaSlicingEngine

/// Main entry point for slicing operations on iOS.
@interface OrcaSlicingEngine : NSObject

/// Initialize the slicing engine. Call once at app startup.
+ (void)initialize;

/// Shared engine instance.
+ (instancetype)sharedEngine;

/// Current slice status.
@property (nonatomic, readonly) OrcaSliceStatus status;

/// Slice a model with the given configuration.
/// Progress is reported via the progressBlock on an unspecified queue.
/// Completion is called on the main queue.
- (void)sliceModel:(OrcaModel *)model
            config:(OrcaPrintConfig *)config
          progress:(nullable OrcaSliceProgressBlock)progressBlock
        completion:(void (^)(OrcaSliceResult * _Nullable result, NSError * _Nullable error))completion;

/// Cancel the current slicing operation.
- (void)cancelSlicing;

/// Get available printer preset names from bundled profiles.
- (NSArray<NSString *> *)availablePrinterPresets;

/// Get available filament preset names from bundled profiles.
- (NSArray<NSString *> *)availableFilamentPresets;

/// Load a printer preset by name.
- (nullable OrcaPrintConfig *)printerPresetNamed:(NSString *)name error:(NSError **)error;

/// Load a filament preset by name.
- (nullable OrcaPrintConfig *)filamentPresetNamed:(NSString *)name error:(NSError **)error;

@end

NS_ASSUME_NONNULL_END
