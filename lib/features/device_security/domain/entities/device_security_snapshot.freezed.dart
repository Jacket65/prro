// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'device_security_snapshot.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$DeviceSecuritySnapshot {

 DevicePlatform get platform;/// Human-readable OS version reported by the platform.
 String get osVersion; bool get hasNfc;/// Rooted on Android, jailbroken on iOS.
 bool get isCompromised; bool get isDeveloperModeEnabled; bool get isDebugModeEnabled;/// Android API level, or `null` on other platforms.
 int? get androidSdkInt;
/// Create a copy of DeviceSecuritySnapshot
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DeviceSecuritySnapshotCopyWith<DeviceSecuritySnapshot> get copyWith => _$DeviceSecuritySnapshotCopyWithImpl<DeviceSecuritySnapshot>(this as DeviceSecuritySnapshot, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DeviceSecuritySnapshot;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DeviceSecuritySnapshot&&(identical(other.platform, _this.platform) || other.platform == _this.platform)&&(identical(other.osVersion, _this.osVersion) || other.osVersion == _this.osVersion)&&(identical(other.hasNfc, _this.hasNfc) || other.hasNfc == _this.hasNfc)&&(identical(other.isCompromised, _this.isCompromised) || other.isCompromised == _this.isCompromised)&&(identical(other.isDeveloperModeEnabled, _this.isDeveloperModeEnabled) || other.isDeveloperModeEnabled == _this.isDeveloperModeEnabled)&&(identical(other.isDebugModeEnabled, _this.isDebugModeEnabled) || other.isDebugModeEnabled == _this.isDebugModeEnabled)&&(identical(other.androidSdkInt, _this.androidSdkInt) || other.androidSdkInt == _this.androidSdkInt));
}


@override
int get hashCode {
  final _this = this as DeviceSecuritySnapshot;
  return Object.hash(runtimeType,_this.platform,_this.osVersion,_this.hasNfc,_this.isCompromised,_this.isDeveloperModeEnabled,_this.isDebugModeEnabled,_this.androidSdkInt);
}

@override
String toString() {
  final _this = this as DeviceSecuritySnapshot;
  return 'DeviceSecuritySnapshot(platform: ${_this.platform}, osVersion: ${_this.osVersion}, hasNfc: ${_this.hasNfc}, isCompromised: ${_this.isCompromised}, isDeveloperModeEnabled: ${_this.isDeveloperModeEnabled}, isDebugModeEnabled: ${_this.isDebugModeEnabled}, androidSdkInt: ${_this.androidSdkInt})';
}


}

/// @nodoc
abstract mixin class $DeviceSecuritySnapshotCopyWith<$Res>  {
  factory $DeviceSecuritySnapshotCopyWith(DeviceSecuritySnapshot value, $Res Function(DeviceSecuritySnapshot) _then) = _$DeviceSecuritySnapshotCopyWithImpl;
@useResult
$Res call({
 DevicePlatform platform, String osVersion, bool hasNfc, bool isCompromised, bool isDeveloperModeEnabled, bool isDebugModeEnabled, int? androidSdkInt
});




}
/// @nodoc
class _$DeviceSecuritySnapshotCopyWithImpl<$Res>
    implements $DeviceSecuritySnapshotCopyWith<$Res> {
  _$DeviceSecuritySnapshotCopyWithImpl(this._self, this._then);

  final DeviceSecuritySnapshot _self;
  final $Res Function(DeviceSecuritySnapshot) _then;

/// Create a copy of DeviceSecuritySnapshot
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? platform = null,Object? osVersion = null,Object? hasNfc = null,Object? isCompromised = null,Object? isDeveloperModeEnabled = null,Object? isDebugModeEnabled = null,Object? androidSdkInt = freezed,}) {
  return _then(DeviceSecuritySnapshot(
platform: null == platform ? _self.platform : platform // ignore: cast_nullable_to_non_nullable
as DevicePlatform,osVersion: null == osVersion ? _self.osVersion : osVersion // ignore: cast_nullable_to_non_nullable
as String,hasNfc: null == hasNfc ? _self.hasNfc : hasNfc // ignore: cast_nullable_to_non_nullable
as bool,isCompromised: null == isCompromised ? _self.isCompromised : isCompromised // ignore: cast_nullable_to_non_nullable
as bool,isDeveloperModeEnabled: null == isDeveloperModeEnabled ? _self.isDeveloperModeEnabled : isDeveloperModeEnabled // ignore: cast_nullable_to_non_nullable
as bool,isDebugModeEnabled: null == isDebugModeEnabled ? _self.isDebugModeEnabled : isDebugModeEnabled // ignore: cast_nullable_to_non_nullable
as bool,androidSdkInt: freezed == androidSdkInt ? _self.androidSdkInt : androidSdkInt // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [DeviceSecuritySnapshot].
extension DeviceSecuritySnapshotPatterns on DeviceSecuritySnapshot {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DeviceSecuritySnapshot value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DeviceSecuritySnapshot() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DeviceSecuritySnapshot value)  $default,){
final _that = this;
switch (_that) {
case _DeviceSecuritySnapshot():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DeviceSecuritySnapshot value)?  $default,){
final _that = this;
switch (_that) {
case _DeviceSecuritySnapshot() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DevicePlatform platform,  String osVersion,  bool hasNfc,  bool isCompromised,  bool isDeveloperModeEnabled,  bool isDebugModeEnabled,  int? androidSdkInt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DeviceSecuritySnapshot() when $default != null:
return $default(_that.platform,_that.osVersion,_that.hasNfc,_that.isCompromised,_that.isDeveloperModeEnabled,_that.isDebugModeEnabled,_that.androidSdkInt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DevicePlatform platform,  String osVersion,  bool hasNfc,  bool isCompromised,  bool isDeveloperModeEnabled,  bool isDebugModeEnabled,  int? androidSdkInt)  $default,) {final _that = this;
switch (_that) {
case _DeviceSecuritySnapshot():
return $default(_that.platform,_that.osVersion,_that.hasNfc,_that.isCompromised,_that.isDeveloperModeEnabled,_that.isDebugModeEnabled,_that.androidSdkInt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DevicePlatform platform,  String osVersion,  bool hasNfc,  bool isCompromised,  bool isDeveloperModeEnabled,  bool isDebugModeEnabled,  int? androidSdkInt)?  $default,) {final _that = this;
switch (_that) {
case _DeviceSecuritySnapshot() when $default != null:
return $default(_that.platform,_that.osVersion,_that.hasNfc,_that.isCompromised,_that.isDeveloperModeEnabled,_that.isDebugModeEnabled,_that.androidSdkInt);case _:
  return null;

}
}

}

/// @nodoc


class _DeviceSecuritySnapshot implements DeviceSecuritySnapshot {
  const _DeviceSecuritySnapshot({required this.platform, required this.osVersion, required this.hasNfc, required this.isCompromised, required this.isDeveloperModeEnabled, required this.isDebugModeEnabled, this.androidSdkInt});
  

@override final  DevicePlatform platform;
/// Human-readable OS version reported by the platform.
@override final  String osVersion;
@override final  bool hasNfc;
/// Rooted on Android, jailbroken on iOS.
@override final  bool isCompromised;
@override final  bool isDeveloperModeEnabled;
@override final  bool isDebugModeEnabled;
/// Android API level, or `null` on other platforms.
@override final  int? androidSdkInt;

/// Create a copy of DeviceSecuritySnapshot
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DeviceSecuritySnapshotCopyWith<_DeviceSecuritySnapshot> get copyWith => __$DeviceSecuritySnapshotCopyWithImpl<_DeviceSecuritySnapshot>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DeviceSecuritySnapshot&&(identical(other.platform, platform) || other.platform == platform)&&(identical(other.osVersion, osVersion) || other.osVersion == osVersion)&&(identical(other.hasNfc, hasNfc) || other.hasNfc == hasNfc)&&(identical(other.isCompromised, isCompromised) || other.isCompromised == isCompromised)&&(identical(other.isDeveloperModeEnabled, isDeveloperModeEnabled) || other.isDeveloperModeEnabled == isDeveloperModeEnabled)&&(identical(other.isDebugModeEnabled, isDebugModeEnabled) || other.isDebugModeEnabled == isDebugModeEnabled)&&(identical(other.androidSdkInt, androidSdkInt) || other.androidSdkInt == androidSdkInt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,platform,osVersion,hasNfc,isCompromised,isDeveloperModeEnabled,isDebugModeEnabled,androidSdkInt);
}

@override
String toString() {
    return 'DeviceSecuritySnapshot(platform: $platform, osVersion: $osVersion, hasNfc: $hasNfc, isCompromised: $isCompromised, isDeveloperModeEnabled: $isDeveloperModeEnabled, isDebugModeEnabled: $isDebugModeEnabled, androidSdkInt: $androidSdkInt)';
}


}

/// @nodoc
abstract mixin class _$DeviceSecuritySnapshotCopyWith<$Res> implements $DeviceSecuritySnapshotCopyWith<$Res> {
  factory _$DeviceSecuritySnapshotCopyWith(_DeviceSecuritySnapshot value, $Res Function(_DeviceSecuritySnapshot) _then) = __$DeviceSecuritySnapshotCopyWithImpl;
@override @useResult
$Res call({
 DevicePlatform platform, String osVersion, bool hasNfc, bool isCompromised, bool isDeveloperModeEnabled, bool isDebugModeEnabled, int? androidSdkInt
});




}
/// @nodoc
class __$DeviceSecuritySnapshotCopyWithImpl<$Res>
    implements _$DeviceSecuritySnapshotCopyWith<$Res> {
  __$DeviceSecuritySnapshotCopyWithImpl(this._self, this._then);

  final _DeviceSecuritySnapshot _self;
  final $Res Function(_DeviceSecuritySnapshot) _then;

/// Create a copy of DeviceSecuritySnapshot
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? platform = null,Object? osVersion = null,Object? hasNfc = null,Object? isCompromised = null,Object? isDeveloperModeEnabled = null,Object? isDebugModeEnabled = null,Object? androidSdkInt = freezed,}) {
  return _then(_DeviceSecuritySnapshot(
platform: null == platform ? _self.platform : platform // ignore: cast_nullable_to_non_nullable
as DevicePlatform,osVersion: null == osVersion ? _self.osVersion : osVersion // ignore: cast_nullable_to_non_nullable
as String,hasNfc: null == hasNfc ? _self.hasNfc : hasNfc // ignore: cast_nullable_to_non_nullable
as bool,isCompromised: null == isCompromised ? _self.isCompromised : isCompromised // ignore: cast_nullable_to_non_nullable
as bool,isDeveloperModeEnabled: null == isDeveloperModeEnabled ? _self.isDeveloperModeEnabled : isDeveloperModeEnabled // ignore: cast_nullable_to_non_nullable
as bool,isDebugModeEnabled: null == isDebugModeEnabled ? _self.isDebugModeEnabled : isDebugModeEnabled // ignore: cast_nullable_to_non_nullable
as bool,androidSdkInt: freezed == androidSdkInt ? _self.androidSdkInt : androidSdkInt // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

// dart format on
