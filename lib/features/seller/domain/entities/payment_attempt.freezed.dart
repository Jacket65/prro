// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'payment_attempt.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PaymentAttempt {

 String get attemptId; String get idempotencyKey; PaymentMethod get method; List<Product> get cartSnapshot; int get totalKopecks; int get tenderedKopecks; String get ownerUsername; bool get hadAmbiguousOutcome; PaymentAttemptStatus get status; DateTime get createdAt; DateTime get updatedAt; String? get orderId; String? get terminalSessionId;
/// Create a copy of PaymentAttempt
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PaymentAttemptCopyWith<PaymentAttempt> get copyWith => _$PaymentAttemptCopyWithImpl<PaymentAttempt>(this as PaymentAttempt, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PaymentAttempt;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PaymentAttempt&&(identical(other.attemptId, _this.attemptId) || other.attemptId == _this.attemptId)&&(identical(other.idempotencyKey, _this.idempotencyKey) || other.idempotencyKey == _this.idempotencyKey)&&(identical(other.method, _this.method) || other.method == _this.method)&&const DeepCollectionEquality().equals(other.cartSnapshot, _this.cartSnapshot)&&(identical(other.totalKopecks, _this.totalKopecks) || other.totalKopecks == _this.totalKopecks)&&(identical(other.tenderedKopecks, _this.tenderedKopecks) || other.tenderedKopecks == _this.tenderedKopecks)&&(identical(other.ownerUsername, _this.ownerUsername) || other.ownerUsername == _this.ownerUsername)&&(identical(other.hadAmbiguousOutcome, _this.hadAmbiguousOutcome) || other.hadAmbiguousOutcome == _this.hadAmbiguousOutcome)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt)&&(identical(other.orderId, _this.orderId) || other.orderId == _this.orderId)&&(identical(other.terminalSessionId, _this.terminalSessionId) || other.terminalSessionId == _this.terminalSessionId));
}


@override
int get hashCode {
  final _this = this as PaymentAttempt;
  return Object.hash(runtimeType,_this.attemptId,_this.idempotencyKey,_this.method,const DeepCollectionEquality().hash(_this.cartSnapshot),_this.totalKopecks,_this.tenderedKopecks,_this.ownerUsername,_this.hadAmbiguousOutcome,_this.status,_this.createdAt,_this.updatedAt,_this.orderId,_this.terminalSessionId);
}

@override
String toString() {
  final _this = this as PaymentAttempt;
  return 'PaymentAttempt(attemptId: ${_this.attemptId}, idempotencyKey: ${_this.idempotencyKey}, method: ${_this.method}, cartSnapshot: ${_this.cartSnapshot}, totalKopecks: ${_this.totalKopecks}, tenderedKopecks: ${_this.tenderedKopecks}, ownerUsername: ${_this.ownerUsername}, hadAmbiguousOutcome: ${_this.hadAmbiguousOutcome}, status: ${_this.status}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt}, orderId: ${_this.orderId}, terminalSessionId: ${_this.terminalSessionId})';
}


}

/// @nodoc
abstract mixin class $PaymentAttemptCopyWith<$Res>  {
  factory $PaymentAttemptCopyWith(PaymentAttempt value, $Res Function(PaymentAttempt) _then) = _$PaymentAttemptCopyWithImpl;
@useResult
$Res call({
 String attemptId, String idempotencyKey, PaymentMethod method, List<Product> cartSnapshot, int totalKopecks, int tenderedKopecks, String ownerUsername, bool hadAmbiguousOutcome, PaymentAttemptStatus status, DateTime createdAt, DateTime updatedAt, String? orderId, String? terminalSessionId
});




}
/// @nodoc
class _$PaymentAttemptCopyWithImpl<$Res>
    implements $PaymentAttemptCopyWith<$Res> {
  _$PaymentAttemptCopyWithImpl(this._self, this._then);

  final PaymentAttempt _self;
  final $Res Function(PaymentAttempt) _then;

/// Create a copy of PaymentAttempt
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? attemptId = null,Object? idempotencyKey = null,Object? method = null,Object? cartSnapshot = null,Object? totalKopecks = null,Object? tenderedKopecks = null,Object? ownerUsername = null,Object? hadAmbiguousOutcome = null,Object? status = null,Object? createdAt = null,Object? updatedAt = null,Object? orderId = freezed,Object? terminalSessionId = freezed,}) {
  return _then(PaymentAttempt(
attemptId: null == attemptId ? _self.attemptId : attemptId // ignore: cast_nullable_to_non_nullable
as String,idempotencyKey: null == idempotencyKey ? _self.idempotencyKey : idempotencyKey // ignore: cast_nullable_to_non_nullable
as String,method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as PaymentMethod,cartSnapshot: null == cartSnapshot ? _self.cartSnapshot : cartSnapshot // ignore: cast_nullable_to_non_nullable
as List<Product>,totalKopecks: null == totalKopecks ? _self.totalKopecks : totalKopecks // ignore: cast_nullable_to_non_nullable
as int,tenderedKopecks: null == tenderedKopecks ? _self.tenderedKopecks : tenderedKopecks // ignore: cast_nullable_to_non_nullable
as int,ownerUsername: null == ownerUsername ? _self.ownerUsername : ownerUsername // ignore: cast_nullable_to_non_nullable
as String,hadAmbiguousOutcome: null == hadAmbiguousOutcome ? _self.hadAmbiguousOutcome : hadAmbiguousOutcome // ignore: cast_nullable_to_non_nullable
as bool,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as PaymentAttemptStatus,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,orderId: freezed == orderId ? _self.orderId : orderId // ignore: cast_nullable_to_non_nullable
as String?,terminalSessionId: freezed == terminalSessionId ? _self.terminalSessionId : terminalSessionId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [PaymentAttempt].
extension PaymentAttemptPatterns on PaymentAttempt {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PaymentAttempt value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PaymentAttempt() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PaymentAttempt value)  $default,){
final _that = this;
switch (_that) {
case _PaymentAttempt():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PaymentAttempt value)?  $default,){
final _that = this;
switch (_that) {
case _PaymentAttempt() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String attemptId,  String idempotencyKey,  PaymentMethod method,  List<Product> cartSnapshot,  int totalKopecks,  int tenderedKopecks,  String ownerUsername,  bool hadAmbiguousOutcome,  PaymentAttemptStatus status,  DateTime createdAt,  DateTime updatedAt,  String? orderId,  String? terminalSessionId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PaymentAttempt() when $default != null:
return $default(_that.attemptId,_that.idempotencyKey,_that.method,_that.cartSnapshot,_that.totalKopecks,_that.tenderedKopecks,_that.ownerUsername,_that.hadAmbiguousOutcome,_that.status,_that.createdAt,_that.updatedAt,_that.orderId,_that.terminalSessionId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String attemptId,  String idempotencyKey,  PaymentMethod method,  List<Product> cartSnapshot,  int totalKopecks,  int tenderedKopecks,  String ownerUsername,  bool hadAmbiguousOutcome,  PaymentAttemptStatus status,  DateTime createdAt,  DateTime updatedAt,  String? orderId,  String? terminalSessionId)  $default,) {final _that = this;
switch (_that) {
case _PaymentAttempt():
return $default(_that.attemptId,_that.idempotencyKey,_that.method,_that.cartSnapshot,_that.totalKopecks,_that.tenderedKopecks,_that.ownerUsername,_that.hadAmbiguousOutcome,_that.status,_that.createdAt,_that.updatedAt,_that.orderId,_that.terminalSessionId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String attemptId,  String idempotencyKey,  PaymentMethod method,  List<Product> cartSnapshot,  int totalKopecks,  int tenderedKopecks,  String ownerUsername,  bool hadAmbiguousOutcome,  PaymentAttemptStatus status,  DateTime createdAt,  DateTime updatedAt,  String? orderId,  String? terminalSessionId)?  $default,) {final _that = this;
switch (_that) {
case _PaymentAttempt() when $default != null:
return $default(_that.attemptId,_that.idempotencyKey,_that.method,_that.cartSnapshot,_that.totalKopecks,_that.tenderedKopecks,_that.ownerUsername,_that.hadAmbiguousOutcome,_that.status,_that.createdAt,_that.updatedAt,_that.orderId,_that.terminalSessionId);case _:
  return null;

}
}

}

/// @nodoc


class _PaymentAttempt implements PaymentAttempt {
  const _PaymentAttempt({required this.attemptId, required this.idempotencyKey, required this.method, required  List<Product> cartSnapshot, required this.totalKopecks, required this.tenderedKopecks, required this.ownerUsername, required this.hadAmbiguousOutcome, required this.status, required this.createdAt, required this.updatedAt, this.orderId, this.terminalSessionId}): _cartSnapshot = cartSnapshot;
  

@override final  String attemptId;
@override final  String idempotencyKey;
@override final  PaymentMethod method;
 final  List<Product> _cartSnapshot;
@override List<Product> get cartSnapshot {
  if (_cartSnapshot is EqualUnmodifiableListView) return _cartSnapshot;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_cartSnapshot);
}

@override final  int totalKopecks;
@override final  int tenderedKopecks;
@override final  String ownerUsername;
@override final  bool hadAmbiguousOutcome;
@override final  PaymentAttemptStatus status;
@override final  DateTime createdAt;
@override final  DateTime updatedAt;
@override final  String? orderId;
@override final  String? terminalSessionId;

/// Create a copy of PaymentAttempt
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PaymentAttemptCopyWith<_PaymentAttempt> get copyWith => __$PaymentAttemptCopyWithImpl<_PaymentAttempt>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PaymentAttempt&&(identical(other.attemptId, attemptId) || other.attemptId == attemptId)&&(identical(other.idempotencyKey, idempotencyKey) || other.idempotencyKey == idempotencyKey)&&(identical(other.method, method) || other.method == method)&&const DeepCollectionEquality().equals(other.cartSnapshot, _cartSnapshot)&&(identical(other.totalKopecks, totalKopecks) || other.totalKopecks == totalKopecks)&&(identical(other.tenderedKopecks, tenderedKopecks) || other.tenderedKopecks == tenderedKopecks)&&(identical(other.ownerUsername, ownerUsername) || other.ownerUsername == ownerUsername)&&(identical(other.hadAmbiguousOutcome, hadAmbiguousOutcome) || other.hadAmbiguousOutcome == hadAmbiguousOutcome)&&(identical(other.status, status) || other.status == status)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.orderId, orderId) || other.orderId == orderId)&&(identical(other.terminalSessionId, terminalSessionId) || other.terminalSessionId == terminalSessionId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,attemptId,idempotencyKey,method,const DeepCollectionEquality().hash(_cartSnapshot),totalKopecks,tenderedKopecks,ownerUsername,hadAmbiguousOutcome,status,createdAt,updatedAt,orderId,terminalSessionId);
}

@override
String toString() {
    return 'PaymentAttempt(attemptId: $attemptId, idempotencyKey: $idempotencyKey, method: $method, cartSnapshot: $cartSnapshot, totalKopecks: $totalKopecks, tenderedKopecks: $tenderedKopecks, ownerUsername: $ownerUsername, hadAmbiguousOutcome: $hadAmbiguousOutcome, status: $status, createdAt: $createdAt, updatedAt: $updatedAt, orderId: $orderId, terminalSessionId: $terminalSessionId)';
}


}

/// @nodoc
abstract mixin class _$PaymentAttemptCopyWith<$Res> implements $PaymentAttemptCopyWith<$Res> {
  factory _$PaymentAttemptCopyWith(_PaymentAttempt value, $Res Function(_PaymentAttempt) _then) = __$PaymentAttemptCopyWithImpl;
@override @useResult
$Res call({
 String attemptId, String idempotencyKey, PaymentMethod method, List<Product> cartSnapshot, int totalKopecks, int tenderedKopecks, String ownerUsername, bool hadAmbiguousOutcome, PaymentAttemptStatus status, DateTime createdAt, DateTime updatedAt, String? orderId, String? terminalSessionId
});




}
/// @nodoc
class __$PaymentAttemptCopyWithImpl<$Res>
    implements _$PaymentAttemptCopyWith<$Res> {
  __$PaymentAttemptCopyWithImpl(this._self, this._then);

  final _PaymentAttempt _self;
  final $Res Function(_PaymentAttempt) _then;

/// Create a copy of PaymentAttempt
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? attemptId = null,Object? idempotencyKey = null,Object? method = null,Object? cartSnapshot = null,Object? totalKopecks = null,Object? tenderedKopecks = null,Object? ownerUsername = null,Object? hadAmbiguousOutcome = null,Object? status = null,Object? createdAt = null,Object? updatedAt = null,Object? orderId = freezed,Object? terminalSessionId = freezed,}) {
  return _then(_PaymentAttempt(
attemptId: null == attemptId ? _self.attemptId : attemptId // ignore: cast_nullable_to_non_nullable
as String,idempotencyKey: null == idempotencyKey ? _self.idempotencyKey : idempotencyKey // ignore: cast_nullable_to_non_nullable
as String,method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as PaymentMethod,cartSnapshot: null == cartSnapshot ? _self._cartSnapshot : cartSnapshot // ignore: cast_nullable_to_non_nullable
as List<Product>,totalKopecks: null == totalKopecks ? _self.totalKopecks : totalKopecks // ignore: cast_nullable_to_non_nullable
as int,tenderedKopecks: null == tenderedKopecks ? _self.tenderedKopecks : tenderedKopecks // ignore: cast_nullable_to_non_nullable
as int,ownerUsername: null == ownerUsername ? _self.ownerUsername : ownerUsername // ignore: cast_nullable_to_non_nullable
as String,hadAmbiguousOutcome: null == hadAmbiguousOutcome ? _self.hadAmbiguousOutcome : hadAmbiguousOutcome // ignore: cast_nullable_to_non_nullable
as bool,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as PaymentAttemptStatus,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,orderId: freezed == orderId ? _self.orderId : orderId // ignore: cast_nullable_to_non_nullable
as String?,terminalSessionId: freezed == terminalSessionId ? _self.terminalSessionId : terminalSessionId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
