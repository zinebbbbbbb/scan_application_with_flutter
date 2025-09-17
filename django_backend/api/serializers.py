from rest_framework import serializers
from .models import User, PasswordResetToken
from django.utils import timezone


class UserRegistrationSerializer(serializers.ModelSerializer):
    password = serializers.CharField(min_length=6, max_length=100, write_only=True)

    class Meta:
        model = User 
        fields = ['name', 'email', 'password']

    def create(self, validated_data):
        return User.objects.create_user(**validated_data)


class UserLoginSerializer(serializers.ModelSerializer):
    password = serializers.CharField(write_only=True)
    email = serializers.CharField(max_length=255)

    class Meta:
        model = User 
        fields = ['email', 'password']

    
class UserDetailsSerializer(serializers.ModelSerializer):
    class Meta:
        model = User 
        fields = ['email', 'name', 'is_staff'] 

class AdminUserListSerializer(serializers.ModelSerializer):

    class Meta:
        model = User
        fields = ['id', 'email', 'name', 'is_active', 'is_staff', 'date_joined', 'last_login']

class AdminUserDetailSerializer(serializers.ModelSerializer):
    """Serializer for admin user detail/edit view"""
    class Meta:
        model = User
        fields = ['id', 'email', 'name', 'is_active', 'is_staff', 'date_joined', 'last_login']
        read_only_fields = ['id', 'date_joined', 'last_login']

class ForgotPasswordSerializer(serializers.Serializer):
    email = serializers.EmailField(required=True)

    def validate_email(self, value):
        """
        Validate email format and normalize it
        """
        if not value:
            raise serializers.ValidationError("Email is required.")
        return value.lower().strip()

class ResetPasswordSerializer(serializers.Serializer):
    token = serializers.UUIDField(required=True)
    new_password = serializers.CharField(min_length=6, max_length=100, required=True, write_only=True)
    confirm_password = serializers.CharField(min_length=6, max_length=100, required=True, write_only=True)

    def validate(self, data):
        """
        Check that the two password entries match and token is valid.
        """
        if data['new_password'] != data['confirm_password']:
            raise serializers.ValidationError("Passwords do not match.")
        
        # Validate token exists and is not expired
        try:
            token_obj = PasswordResetToken.objects.get(
                token=data['token'], 
                is_used=False
            )
            if token_obj.is_expired():
                raise serializers.ValidationError("Reset token has expired.")
            
            # Add the token object to validated data for use in view
            data['token_obj'] = token_obj
            
        except PasswordResetToken.DoesNotExist:
            raise serializers.ValidationError("Invalid or expired reset token.")
        
        return data

class VerifyResetTokenSerializer(serializers.Serializer):
    token = serializers.UUIDField(required=True)

    def validate_token(self, value):
        """
        Validate that token exists and is not expired
        """
        try:
            token_obj = PasswordResetToken.objects.get(token=value, is_used=False)
            if token_obj.is_expired():
                raise serializers.ValidationError("Token has expired.")
            return value
        except PasswordResetToken.DoesNotExist:
            raise serializers.ValidationError("Invalid token.")