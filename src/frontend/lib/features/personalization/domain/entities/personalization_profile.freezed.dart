// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'personalization_profile.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PersonalizationProfile {

 PrimaryGoal get primaryGoal; List<PainPoint> get painPoints; List<CookingStyle> get cookingStyles; List<String> get lovedIngredients; DateTime? get onboardingCompletedAt;
/// Create a copy of PersonalizationProfile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PersonalizationProfileCopyWith<PersonalizationProfile> get copyWith => _$PersonalizationProfileCopyWithImpl<PersonalizationProfile>(this as PersonalizationProfile, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PersonalizationProfile&&(identical(other.primaryGoal, primaryGoal) || other.primaryGoal == primaryGoal)&&const DeepCollectionEquality().equals(other.painPoints, painPoints)&&const DeepCollectionEquality().equals(other.cookingStyles, cookingStyles)&&const DeepCollectionEquality().equals(other.lovedIngredients, lovedIngredients)&&(identical(other.onboardingCompletedAt, onboardingCompletedAt) || other.onboardingCompletedAt == onboardingCompletedAt));
}


@override
int get hashCode => Object.hash(runtimeType,primaryGoal,const DeepCollectionEquality().hash(painPoints),const DeepCollectionEquality().hash(cookingStyles),const DeepCollectionEquality().hash(lovedIngredients),onboardingCompletedAt);

@override
String toString() {
  return 'PersonalizationProfile(primaryGoal: $primaryGoal, painPoints: $painPoints, cookingStyles: $cookingStyles, lovedIngredients: $lovedIngredients, onboardingCompletedAt: $onboardingCompletedAt)';
}


}

/// @nodoc
abstract mixin class $PersonalizationProfileCopyWith<$Res>  {
  factory $PersonalizationProfileCopyWith(PersonalizationProfile value, $Res Function(PersonalizationProfile) _then) = _$PersonalizationProfileCopyWithImpl;
@useResult
$Res call({
 PrimaryGoal primaryGoal, List<PainPoint> painPoints, List<CookingStyle> cookingStyles, List<String> lovedIngredients, DateTime? onboardingCompletedAt
});




}
/// @nodoc
class _$PersonalizationProfileCopyWithImpl<$Res>
    implements $PersonalizationProfileCopyWith<$Res> {
  _$PersonalizationProfileCopyWithImpl(this._self, this._then);

  final PersonalizationProfile _self;
  final $Res Function(PersonalizationProfile) _then;

/// Create a copy of PersonalizationProfile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? primaryGoal = null,Object? painPoints = null,Object? cookingStyles = null,Object? lovedIngredients = null,Object? onboardingCompletedAt = freezed,}) {
  return _then(_self.copyWith(
primaryGoal: null == primaryGoal ? _self.primaryGoal : primaryGoal // ignore: cast_nullable_to_non_nullable
as PrimaryGoal,painPoints: null == painPoints ? _self.painPoints : painPoints // ignore: cast_nullable_to_non_nullable
as List<PainPoint>,cookingStyles: null == cookingStyles ? _self.cookingStyles : cookingStyles // ignore: cast_nullable_to_non_nullable
as List<CookingStyle>,lovedIngredients: null == lovedIngredients ? _self.lovedIngredients : lovedIngredients // ignore: cast_nullable_to_non_nullable
as List<String>,onboardingCompletedAt: freezed == onboardingCompletedAt ? _self.onboardingCompletedAt : onboardingCompletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [PersonalizationProfile].
extension PersonalizationProfilePatterns on PersonalizationProfile {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PersonalizationProfile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PersonalizationProfile() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PersonalizationProfile value)  $default,){
final _that = this;
switch (_that) {
case _PersonalizationProfile():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PersonalizationProfile value)?  $default,){
final _that = this;
switch (_that) {
case _PersonalizationProfile() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( PrimaryGoal primaryGoal,  List<PainPoint> painPoints,  List<CookingStyle> cookingStyles,  List<String> lovedIngredients,  DateTime? onboardingCompletedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PersonalizationProfile() when $default != null:
return $default(_that.primaryGoal,_that.painPoints,_that.cookingStyles,_that.lovedIngredients,_that.onboardingCompletedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( PrimaryGoal primaryGoal,  List<PainPoint> painPoints,  List<CookingStyle> cookingStyles,  List<String> lovedIngredients,  DateTime? onboardingCompletedAt)  $default,) {final _that = this;
switch (_that) {
case _PersonalizationProfile():
return $default(_that.primaryGoal,_that.painPoints,_that.cookingStyles,_that.lovedIngredients,_that.onboardingCompletedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( PrimaryGoal primaryGoal,  List<PainPoint> painPoints,  List<CookingStyle> cookingStyles,  List<String> lovedIngredients,  DateTime? onboardingCompletedAt)?  $default,) {final _that = this;
switch (_that) {
case _PersonalizationProfile() when $default != null:
return $default(_that.primaryGoal,_that.painPoints,_that.cookingStyles,_that.lovedIngredients,_that.onboardingCompletedAt);case _:
  return null;

}
}

}

/// @nodoc


class _PersonalizationProfile extends PersonalizationProfile {
  const _PersonalizationProfile({this.primaryGoal = PrimaryGoal.reduceWaste, final  List<PainPoint> painPoints = const <PainPoint>[], final  List<CookingStyle> cookingStyles = const <CookingStyle>[], final  List<String> lovedIngredients = const <String>[], this.onboardingCompletedAt}): _painPoints = painPoints,_cookingStyles = cookingStyles,_lovedIngredients = lovedIngredients,super._();
  

@override@JsonKey() final  PrimaryGoal primaryGoal;
 final  List<PainPoint> _painPoints;
@override@JsonKey() List<PainPoint> get painPoints {
  if (_painPoints is EqualUnmodifiableListView) return _painPoints;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_painPoints);
}

 final  List<CookingStyle> _cookingStyles;
@override@JsonKey() List<CookingStyle> get cookingStyles {
  if (_cookingStyles is EqualUnmodifiableListView) return _cookingStyles;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_cookingStyles);
}

 final  List<String> _lovedIngredients;
@override@JsonKey() List<String> get lovedIngredients {
  if (_lovedIngredients is EqualUnmodifiableListView) return _lovedIngredients;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_lovedIngredients);
}

@override final  DateTime? onboardingCompletedAt;

/// Create a copy of PersonalizationProfile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PersonalizationProfileCopyWith<_PersonalizationProfile> get copyWith => __$PersonalizationProfileCopyWithImpl<_PersonalizationProfile>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PersonalizationProfile&&(identical(other.primaryGoal, primaryGoal) || other.primaryGoal == primaryGoal)&&const DeepCollectionEquality().equals(other._painPoints, _painPoints)&&const DeepCollectionEquality().equals(other._cookingStyles, _cookingStyles)&&const DeepCollectionEquality().equals(other._lovedIngredients, _lovedIngredients)&&(identical(other.onboardingCompletedAt, onboardingCompletedAt) || other.onboardingCompletedAt == onboardingCompletedAt));
}


@override
int get hashCode => Object.hash(runtimeType,primaryGoal,const DeepCollectionEquality().hash(_painPoints),const DeepCollectionEquality().hash(_cookingStyles),const DeepCollectionEquality().hash(_lovedIngredients),onboardingCompletedAt);

@override
String toString() {
  return 'PersonalizationProfile(primaryGoal: $primaryGoal, painPoints: $painPoints, cookingStyles: $cookingStyles, lovedIngredients: $lovedIngredients, onboardingCompletedAt: $onboardingCompletedAt)';
}


}

/// @nodoc
abstract mixin class _$PersonalizationProfileCopyWith<$Res> implements $PersonalizationProfileCopyWith<$Res> {
  factory _$PersonalizationProfileCopyWith(_PersonalizationProfile value, $Res Function(_PersonalizationProfile) _then) = __$PersonalizationProfileCopyWithImpl;
@override @useResult
$Res call({
 PrimaryGoal primaryGoal, List<PainPoint> painPoints, List<CookingStyle> cookingStyles, List<String> lovedIngredients, DateTime? onboardingCompletedAt
});




}
/// @nodoc
class __$PersonalizationProfileCopyWithImpl<$Res>
    implements _$PersonalizationProfileCopyWith<$Res> {
  __$PersonalizationProfileCopyWithImpl(this._self, this._then);

  final _PersonalizationProfile _self;
  final $Res Function(_PersonalizationProfile) _then;

/// Create a copy of PersonalizationProfile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? primaryGoal = null,Object? painPoints = null,Object? cookingStyles = null,Object? lovedIngredients = null,Object? onboardingCompletedAt = freezed,}) {
  return _then(_PersonalizationProfile(
primaryGoal: null == primaryGoal ? _self.primaryGoal : primaryGoal // ignore: cast_nullable_to_non_nullable
as PrimaryGoal,painPoints: null == painPoints ? _self._painPoints : painPoints // ignore: cast_nullable_to_non_nullable
as List<PainPoint>,cookingStyles: null == cookingStyles ? _self._cookingStyles : cookingStyles // ignore: cast_nullable_to_non_nullable
as List<CookingStyle>,lovedIngredients: null == lovedIngredients ? _self._lovedIngredients : lovedIngredients // ignore: cast_nullable_to_non_nullable
as List<String>,onboardingCompletedAt: freezed == onboardingCompletedAt ? _self.onboardingCompletedAt : onboardingCompletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
