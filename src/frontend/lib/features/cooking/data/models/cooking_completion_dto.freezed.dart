// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'cooking_completion_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CookingCompletionDto {

 CookingSessionDto get session; List<CookingConsumptionDto> get consumptions;@JsonKey(name: 'updated_batches') List<CookingBatchBalanceDto> get balances;
/// Create a copy of CookingCompletionDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CookingCompletionDtoCopyWith<CookingCompletionDto> get copyWith => _$CookingCompletionDtoCopyWithImpl<CookingCompletionDto>(this as CookingCompletionDto, _$identity);

  /// Serializes this CookingCompletionDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CookingCompletionDto&&(identical(other.session, session) || other.session == session)&&const DeepCollectionEquality().equals(other.consumptions, consumptions)&&const DeepCollectionEquality().equals(other.balances, balances));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,session,const DeepCollectionEquality().hash(consumptions),const DeepCollectionEquality().hash(balances));

@override
String toString() {
  return 'CookingCompletionDto(session: $session, consumptions: $consumptions, balances: $balances)';
}


}

/// @nodoc
abstract mixin class $CookingCompletionDtoCopyWith<$Res>  {
  factory $CookingCompletionDtoCopyWith(CookingCompletionDto value, $Res Function(CookingCompletionDto) _then) = _$CookingCompletionDtoCopyWithImpl;
@useResult
$Res call({
 CookingSessionDto session, List<CookingConsumptionDto> consumptions,@JsonKey(name: 'updated_batches') List<CookingBatchBalanceDto> balances
});


$CookingSessionDtoCopyWith<$Res> get session;

}
/// @nodoc
class _$CookingCompletionDtoCopyWithImpl<$Res>
    implements $CookingCompletionDtoCopyWith<$Res> {
  _$CookingCompletionDtoCopyWithImpl(this._self, this._then);

  final CookingCompletionDto _self;
  final $Res Function(CookingCompletionDto) _then;

/// Create a copy of CookingCompletionDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? session = null,Object? consumptions = null,Object? balances = null,}) {
  return _then(_self.copyWith(
session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as CookingSessionDto,consumptions: null == consumptions ? _self.consumptions : consumptions // ignore: cast_nullable_to_non_nullable
as List<CookingConsumptionDto>,balances: null == balances ? _self.balances : balances // ignore: cast_nullable_to_non_nullable
as List<CookingBatchBalanceDto>,
  ));
}
/// Create a copy of CookingCompletionDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CookingSessionDtoCopyWith<$Res> get session {
  
  return $CookingSessionDtoCopyWith<$Res>(_self.session, (value) {
    return _then(_self.copyWith(session: value));
  });
}
}


/// Adds pattern-matching-related methods to [CookingCompletionDto].
extension CookingCompletionDtoPatterns on CookingCompletionDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CookingCompletionDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CookingCompletionDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CookingCompletionDto value)  $default,){
final _that = this;
switch (_that) {
case _CookingCompletionDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CookingCompletionDto value)?  $default,){
final _that = this;
switch (_that) {
case _CookingCompletionDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( CookingSessionDto session,  List<CookingConsumptionDto> consumptions, @JsonKey(name: 'updated_batches')  List<CookingBatchBalanceDto> balances)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CookingCompletionDto() when $default != null:
return $default(_that.session,_that.consumptions,_that.balances);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( CookingSessionDto session,  List<CookingConsumptionDto> consumptions, @JsonKey(name: 'updated_batches')  List<CookingBatchBalanceDto> balances)  $default,) {final _that = this;
switch (_that) {
case _CookingCompletionDto():
return $default(_that.session,_that.consumptions,_that.balances);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( CookingSessionDto session,  List<CookingConsumptionDto> consumptions, @JsonKey(name: 'updated_batches')  List<CookingBatchBalanceDto> balances)?  $default,) {final _that = this;
switch (_that) {
case _CookingCompletionDto() when $default != null:
return $default(_that.session,_that.consumptions,_that.balances);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CookingCompletionDto extends CookingCompletionDto {
  const _CookingCompletionDto({required this.session, required final  List<CookingConsumptionDto> consumptions, @JsonKey(name: 'updated_batches') required final  List<CookingBatchBalanceDto> balances}): _consumptions = consumptions,_balances = balances,super._();
  factory _CookingCompletionDto.fromJson(Map<String, dynamic> json) => _$CookingCompletionDtoFromJson(json);

@override final  CookingSessionDto session;
 final  List<CookingConsumptionDto> _consumptions;
@override List<CookingConsumptionDto> get consumptions {
  if (_consumptions is EqualUnmodifiableListView) return _consumptions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_consumptions);
}

 final  List<CookingBatchBalanceDto> _balances;
@override@JsonKey(name: 'updated_batches') List<CookingBatchBalanceDto> get balances {
  if (_balances is EqualUnmodifiableListView) return _balances;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_balances);
}


/// Create a copy of CookingCompletionDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CookingCompletionDtoCopyWith<_CookingCompletionDto> get copyWith => __$CookingCompletionDtoCopyWithImpl<_CookingCompletionDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CookingCompletionDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CookingCompletionDto&&(identical(other.session, session) || other.session == session)&&const DeepCollectionEquality().equals(other._consumptions, _consumptions)&&const DeepCollectionEquality().equals(other._balances, _balances));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,session,const DeepCollectionEquality().hash(_consumptions),const DeepCollectionEquality().hash(_balances));

@override
String toString() {
  return 'CookingCompletionDto(session: $session, consumptions: $consumptions, balances: $balances)';
}


}

/// @nodoc
abstract mixin class _$CookingCompletionDtoCopyWith<$Res> implements $CookingCompletionDtoCopyWith<$Res> {
  factory _$CookingCompletionDtoCopyWith(_CookingCompletionDto value, $Res Function(_CookingCompletionDto) _then) = __$CookingCompletionDtoCopyWithImpl;
@override @useResult
$Res call({
 CookingSessionDto session, List<CookingConsumptionDto> consumptions,@JsonKey(name: 'updated_batches') List<CookingBatchBalanceDto> balances
});


@override $CookingSessionDtoCopyWith<$Res> get session;

}
/// @nodoc
class __$CookingCompletionDtoCopyWithImpl<$Res>
    implements _$CookingCompletionDtoCopyWith<$Res> {
  __$CookingCompletionDtoCopyWithImpl(this._self, this._then);

  final _CookingCompletionDto _self;
  final $Res Function(_CookingCompletionDto) _then;

/// Create a copy of CookingCompletionDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? session = null,Object? consumptions = null,Object? balances = null,}) {
  return _then(_CookingCompletionDto(
session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as CookingSessionDto,consumptions: null == consumptions ? _self._consumptions : consumptions // ignore: cast_nullable_to_non_nullable
as List<CookingConsumptionDto>,balances: null == balances ? _self._balances : balances // ignore: cast_nullable_to_non_nullable
as List<CookingBatchBalanceDto>,
  ));
}

/// Create a copy of CookingCompletionDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CookingSessionDtoCopyWith<$Res> get session {
  
  return $CookingSessionDtoCopyWith<$Res>(_self.session, (value) {
    return _then(_self.copyWith(session: value));
  });
}
}


/// @nodoc
mixin _$CookingBatchBalanceDto {

@JsonKey(name: 'inventory_batch_id') String get batchId;@JsonKey(name: 'current_quantity') double get quantity; String get unit;
/// Create a copy of CookingBatchBalanceDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CookingBatchBalanceDtoCopyWith<CookingBatchBalanceDto> get copyWith => _$CookingBatchBalanceDtoCopyWithImpl<CookingBatchBalanceDto>(this as CookingBatchBalanceDto, _$identity);

  /// Serializes this CookingBatchBalanceDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CookingBatchBalanceDto&&(identical(other.batchId, batchId) || other.batchId == batchId)&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.unit, unit) || other.unit == unit));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,batchId,quantity,unit);

@override
String toString() {
  return 'CookingBatchBalanceDto(batchId: $batchId, quantity: $quantity, unit: $unit)';
}


}

/// @nodoc
abstract mixin class $CookingBatchBalanceDtoCopyWith<$Res>  {
  factory $CookingBatchBalanceDtoCopyWith(CookingBatchBalanceDto value, $Res Function(CookingBatchBalanceDto) _then) = _$CookingBatchBalanceDtoCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'inventory_batch_id') String batchId,@JsonKey(name: 'current_quantity') double quantity, String unit
});




}
/// @nodoc
class _$CookingBatchBalanceDtoCopyWithImpl<$Res>
    implements $CookingBatchBalanceDtoCopyWith<$Res> {
  _$CookingBatchBalanceDtoCopyWithImpl(this._self, this._then);

  final CookingBatchBalanceDto _self;
  final $Res Function(CookingBatchBalanceDto) _then;

/// Create a copy of CookingBatchBalanceDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? batchId = null,Object? quantity = null,Object? unit = null,}) {
  return _then(_self.copyWith(
batchId: null == batchId ? _self.batchId : batchId // ignore: cast_nullable_to_non_nullable
as String,quantity: null == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as double,unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CookingBatchBalanceDto].
extension CookingBatchBalanceDtoPatterns on CookingBatchBalanceDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CookingBatchBalanceDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CookingBatchBalanceDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CookingBatchBalanceDto value)  $default,){
final _that = this;
switch (_that) {
case _CookingBatchBalanceDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CookingBatchBalanceDto value)?  $default,){
final _that = this;
switch (_that) {
case _CookingBatchBalanceDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'inventory_batch_id')  String batchId, @JsonKey(name: 'current_quantity')  double quantity,  String unit)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CookingBatchBalanceDto() when $default != null:
return $default(_that.batchId,_that.quantity,_that.unit);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'inventory_batch_id')  String batchId, @JsonKey(name: 'current_quantity')  double quantity,  String unit)  $default,) {final _that = this;
switch (_that) {
case _CookingBatchBalanceDto():
return $default(_that.batchId,_that.quantity,_that.unit);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'inventory_batch_id')  String batchId, @JsonKey(name: 'current_quantity')  double quantity,  String unit)?  $default,) {final _that = this;
switch (_that) {
case _CookingBatchBalanceDto() when $default != null:
return $default(_that.batchId,_that.quantity,_that.unit);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CookingBatchBalanceDto extends CookingBatchBalanceDto {
  const _CookingBatchBalanceDto({@JsonKey(name: 'inventory_batch_id') required this.batchId, @JsonKey(name: 'current_quantity') required this.quantity, required this.unit}): super._();
  factory _CookingBatchBalanceDto.fromJson(Map<String, dynamic> json) => _$CookingBatchBalanceDtoFromJson(json);

@override@JsonKey(name: 'inventory_batch_id') final  String batchId;
@override@JsonKey(name: 'current_quantity') final  double quantity;
@override final  String unit;

/// Create a copy of CookingBatchBalanceDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CookingBatchBalanceDtoCopyWith<_CookingBatchBalanceDto> get copyWith => __$CookingBatchBalanceDtoCopyWithImpl<_CookingBatchBalanceDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CookingBatchBalanceDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CookingBatchBalanceDto&&(identical(other.batchId, batchId) || other.batchId == batchId)&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.unit, unit) || other.unit == unit));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,batchId,quantity,unit);

@override
String toString() {
  return 'CookingBatchBalanceDto(batchId: $batchId, quantity: $quantity, unit: $unit)';
}


}

/// @nodoc
abstract mixin class _$CookingBatchBalanceDtoCopyWith<$Res> implements $CookingBatchBalanceDtoCopyWith<$Res> {
  factory _$CookingBatchBalanceDtoCopyWith(_CookingBatchBalanceDto value, $Res Function(_CookingBatchBalanceDto) _then) = __$CookingBatchBalanceDtoCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'inventory_batch_id') String batchId,@JsonKey(name: 'current_quantity') double quantity, String unit
});




}
/// @nodoc
class __$CookingBatchBalanceDtoCopyWithImpl<$Res>
    implements _$CookingBatchBalanceDtoCopyWith<$Res> {
  __$CookingBatchBalanceDtoCopyWithImpl(this._self, this._then);

  final _CookingBatchBalanceDto _self;
  final $Res Function(_CookingBatchBalanceDto) _then;

/// Create a copy of CookingBatchBalanceDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? batchId = null,Object? quantity = null,Object? unit = null,}) {
  return _then(_CookingBatchBalanceDto(
batchId: null == batchId ? _self.batchId : batchId // ignore: cast_nullable_to_non_nullable
as String,quantity: null == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as double,unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
