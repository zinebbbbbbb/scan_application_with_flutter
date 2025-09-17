from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as BaseUserAdmin
from django.utils.html import format_html
from django.urls import reverse
from django.utils.safestring import mark_safe
from .models import User

@admin.register(User)
class UserAdmin(BaseUserAdmin):
    # Customize the list display for your User model
    list_display = ['email', 'name', 'is_active', 'is_staff', 'date_joined', 'last_login', 'user_actions']
    list_filter = ['is_active', 'is_staff', 'is_superuser', 'date_joined']
    search_fields = ['email', 'name']
    ordering = ['-date_joined']
    readonly_fields = ['date_joined', 'last_login', 'id']
    
    # Define fieldsets for the admin form (updated for your model)
    fieldsets = (
        (None, {'fields': ('email', 'password')}),
        ('Personal info', {'fields': ('name',)}),
        ('Permissions', {
            'fields': ('is_active', 'is_staff', 'is_superuser', 'groups', 'user_permissions'),
        }),
        ('Important dates', {'fields': ('last_login', 'date_joined')}),
    )
    
    # Fields for adding new user (updated for your model)
    add_fieldsets = (
        (None, {
            'classes': ('wide',),
            'fields': ('email', 'name', 'password1', 'password2'),
        }),
    )
    
    def user_actions(self, obj):
        """Custom actions for each user"""
        return format_html(
            '<a class="button" href="#" onclick="alert(\'User ID: {}\')">View Details</a>',
            obj.pk
        )
    user_actions.short_description = 'Actions'
    user_actions.allow_tags = True
